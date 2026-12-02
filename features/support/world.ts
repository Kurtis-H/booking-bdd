import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { After, Before, setDefaultTimeout, setWorldConstructor, World } from "@cucumber/cucumber";
import type { Browser, BrowserContext, Page } from "@playwright/test";

/** The booking API, reached through WireMock so a scenario can switch faults on. */
export const API = process.env.API_URL ?? "http://127.0.0.1:8080";
/** WireMock's admin API (the same server). */
export const WIREMOCK = process.env.WIREMOCK_URL ?? API;
/** booking-web's production build, whose /api goes to WireMock. */
export const WEB = process.env.WEB_URL ?? "http://127.0.0.1:4173";
export const ADMIN = { "X-API-Key": "key-admin" };
export const CARD = { exp_month: 12, exp_year: 2034, cvc: "123" };
/** The buyer who asks for someone else's order. Never one of newBuyer()'s. */
export const OTHER_BUYER = "key-user-59";

setDefaultTimeout(60_000);

let nextBuyer = Math.floor(Math.random() * 40);

export type Reply = { status: number; body: any; text: string };

export async function call(method: string, path: string, key?: string, body?: unknown): Promise<Reply> {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (key) headers["X-API-Key"] = key;
  const res = await fetch(`${API}${path}`, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  let parsed: unknown = null;
  try {
    parsed = text ? JSON.parse(text) : null;
  } catch {
    parsed = null;
  }
  return { status: res.status, body: parsed, text };
}

export class BookingWorld extends World {
  buyer = "";
  otherBuyer = "";
  eventId = 0;
  seatIds: number[] = [];
  priceCents = 0;
  chosen: number[] = [];
  last: Reply | null = null;
  orderId = 0;
  browser: Browser | null = null;
  context: BrowserContext | null = null;
  page: Page | null = null;

  newBuyer(): string {
    // Seeded buyers key-user-1 to key-user-50 (51 to 60 are left for OTHER_BUYER and
    // the other suites); rotate so scenarios don't share one.
    nextBuyer = (nextBuyer % 50) + 1;
    return `key-user-${nextBuyer}`;
  }

  async newEvent(seats: number, priceCents: number): Promise<void> {
    const created = await call("POST", "/admin/events", ADMIN["X-API-Key"], {
      name: `BDD ${this.pickle?.name?.slice(0, 40) ?? "scenario"}`,
      venue: "Gherkin Hall",
      starts_at: "2027-06-01T19:00:00Z",
      seats,
      price_cents: priceCents,
    });
    if (created.status !== 201) throw new Error(`creating an event: ${created.status} ${created.text}`);
    this.eventId = created.body.id;
    this.priceCents = priceCents;
    const page = await call("GET", `/events/${this.eventId}/seats?limit=100`);
    this.seatIds = page.body.items.map((s: { id: number }) => s.id);
  }

  async forSale(seatId: number): Promise<boolean> {
    const page = await call("GET", `/events/${this.eventId}/seats?status=available&limit=100`);
    return page.body.items.some((s: { id: number }) => s.id === seatId);
  }

  async buy(seatIds: number[], card: string, key = this.buyer): Promise<Reply> {
    this.chosen = seatIds;
    this.last = await call("POST", "/orders", key, { seat_ids: seatIds, payment: { number: card, ...CARD } });
    if (this.last.status === 201) this.orderId = this.last.body.id;
    return this.last;
  }

  poster = "";
  posterId = 0;
  pickle?: { name: string };
}

setWorldConstructor(BookingWorld);

Before(function (this: BookingWorld, { pickle }) {
  this.pickle = pickle;
});

// Every scenario starts with WireMock passing everything through to the API.
Before(async () => {
  await resetWireMock();
});

After(async function (this: BookingWorld) {
  await this.context?.close();
  await this.browser?.close();
  // KEEP_WIREMOCK=1 leaves the journal for a look: curl localhost:8080/__admin/requests
  if (!process.env.KEEP_WIREMOCK) await resetWireMock();
});

// PLANTED_LEAK=1: WireMock plays an API with a broken ownership check, showing any
// order to OTHER_BUYER (wiremock/leak.json). The privacy scenario must fail (scripts/prove.sh).
const here = dirname(fileURLToPath(import.meta.url));
const mapping = (name: string): string => readFileSync(join(here, "../../wiremock", name), "utf8");

export async function resetWireMock(): Promise<void> {
  await fetch(`${WIREMOCK}/__admin/reset`, { method: "POST" });
  const pass = JSON.parse(mapping("pass-through.json"));
  if (process.env.UPSTREAM_URL) pass.response.proxyBaseUrl = process.env.UPSTREAM_URL;
  const mappings = process.env.PLANTED_LEAK === "1" ? [JSON.parse(mapping("leak.json")), pass] : [pass];
  for (const m of mappings) {
    await fetch(`${WIREMOCK}/__admin/mappings`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(m),
    });
  }
}
