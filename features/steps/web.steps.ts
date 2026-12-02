import { strict as assert } from "node:assert";
import { Given, Then, When } from "@cucumber/cucumber";
import { chromium, expect } from "@playwright/test";
import { ADMIN, type BookingWorld, call, WEB, WIREMOCK } from "../support/world.ts";

// A fault for POST /orders only, above WireMock's pass-through mapping.
async function onPlacingAnOrder(response: Record<string, unknown>): Promise<void> {
  const r = await fetch(`${WIREMOCK}/__admin/mappings`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ priority: 1, request: { method: "POST", url: "/orders" }, response }),
  });
  assert.equal(r.status, 201, await r.text());
}

Given("a buyer signed in to the web app", async function (this: BookingWorld) {
  this.buyer = this.newBuyer();
  // Real Chrome: Playwright's own Chromium is fine here, but CI uses Chrome for the video lab too.
  this.browser = await chromium.launch({ channel: process.env.PW_CHANNEL ?? "chrome" });
  this.context = await this.browser.newContext({ baseURL: WEB });
  await this.context.addInitScript((key) => sessionStorage.setItem("booking.apiKey", key), this.buyer);
  this.page = await this.context.newPage();
});

Given("placing an order fails with status {int}", async (status: number) => {
  await onPlacingAnOrder({
    status,
    headers: { "Content-Type": "application/json" },
    jsonBody: { detail: "Service unavailable" },
  });
});

Given("placing an order takes {int} seconds", async (seconds: number) => {
  await onPlacingAnOrder({
    proxyBaseUrl: process.env.UPSTREAM_URL ?? "http://127.0.0.1:8000",
    fixedDelayMilliseconds: seconds * 1000,
  });
});

Given("placing an order answers with a broken body", async () => {
  await onPlacingAnOrder({ status: 201, headers: { "Content-Type": "application/json" }, body: '{"id": 1, "total_' });
});

async function pickAndFill(world: BookingWorld, card: string) {
  const page = world.page!;
  await page.goto(`/events/${world.eventId}`);
  await page.getByRole("button", { name: /^Seat S-1,/ }).click();
  await page.getByLabel("Card number").fill(card);
  await page.getByLabel("Expiry (MM/YY)").fill("12/34");
  await page.getByLabel("Security code").fill("123");
  return page.getByRole("button", { name: "Buy 1 seat" });
}

When("the buyer picks a seat and pays with the card {string}", async function (this: BookingWorld, card: string) {
  await (await pickAndFill(this, card)).click();
});

When("the buyer picks a seat and double-clicks pay with the card {string}", async function (this: BookingWorld, card: string) {
  await (await pickAndFill(this, card)).dblclick();
});

Then("the buyer sees an error and stays on the event page", async function (this: BookingWorld) {
  const page = this.page!;
  await expect(page.getByRole("alert")).toBeVisible({ timeout: 15_000 });
  await expect(page.getByTestId("order-confirmation")).toHaveCount(0);
  expect(new URL(page.url()).pathname).toBe(`/events/${this.eventId}`);
});

Then("the buyer sees the order confirmation", async function (this: BookingWorld) {
  await expect(this.page!.getByTestId("order-confirmation")).toBeVisible({ timeout: 15_000 });
});

Then("exactly {int} order(s) was/were sent to the API", async (n: number) => {
  const r = await fetch(`${WIREMOCK}/__admin/requests/count`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ method: "POST", url: "/orders" }),
  });
  const { count } = (await r.json()) as { count: number };
  assert.equal(count, n, `${count} order requests reached the API`);
});

Given("a poster in the shop for ${float}", async function (this: BookingWorld, price: number) {
  this.poster = `BDD poster ${Date.now()}`;
  const r = await call("POST", "/admin/products", ADMIN["X-API-Key"], {
    name: this.poster,
    category: "merch",
    price_cents: Math.round(price * 100),
  });
  assert.equal(r.status, 201, r.text);
  this.posterId = r.body.id;
});

When("the buyer adds the poster and double-clicks pay with the card {string}", async function (this: BookingWorld, card: string) {
  const page = this.page!;
  await page.goto("/shop");
  await page.getByRole("button", { name: `One more ${this.poster}` }).click();
  await page.getByLabel("Card number").fill(card);
  await page.getByLabel("Expiry (MM/YY)").fill("12/34");
  await page.getByLabel("Security code").fill("123");
  await page.getByLabel("Full name").fill("Ada Lovelace");
  await page.getByLabel("Street address").fill("1 Main St");
  await page.getByLabel("City").fill("Eagle Mountain");
  await page.getByLabel("State").selectOption("UT");
  await page.getByLabel("ZIP code").fill("84005");
  await page.getByRole("button", { name: "Buy 1 item" }).dblclick();
});

Then("the buyer has {int} order(s) for the poster", async function (this: BookingWorld, n: number) {
  const r = await call("GET", "/orders?limit=100", this.buyer);
  const withPoster = r.body.items.filter((o: { products: { product_id: number }[] }) =>
    o.products.some((p) => p.product_id === this.posterId),
  );
  assert.equal(withPoster.length, n, `${withPoster.length} orders for the poster`);
});
