import { strict as assert } from "node:assert";
import { Given, Then, When } from "@cucumber/cucumber";
import { ADMIN, type BookingWorld, call, OTHER_BUYER } from "../support/world.ts";

const cents = (dollars: string): number => Math.round(Number(dollars) * 100);

Given("card checkout is on", async () => {
  const r = await call("PUT", "/admin/flags/card_checkout", ADMIN["X-API-Key"], { enabled: true, rollout_percent: 100 });
  assert.equal(r.status, 200, r.text);
  // The API reads flags every few seconds; wait until a buyer sees it.
  const deadline = Date.now() + 15_000;
  while (Date.now() < deadline) {
    const flags = await call("GET", "/flags", "key-user-1");
    if (flags.body?.card_checkout === true) return;
    await new Promise((r) => setTimeout(r, 300));
  }
  throw new Error("card checkout never came on");
});

Given("a buyer", function (this: BookingWorld) {
  this.buyer = this.newBuyer();
});

Given("an event with {int} seats at ${float} each", async function (this: BookingWorld, seats: number, price: number) {
  await this.newEvent(seats, cents(String(price)));
});

Given("another buyer is holding {int} of the seats", async function (this: BookingWorld, n: number) {
  this.otherBuyer = this.newBuyer();
  this.chosen = this.seatIds.slice(0, n);
  const r = await call("PUT", `/events/${this.eventId}/hold`, this.otherBuyer, { seat_ids: this.chosen });
  assert.equal(r.status, 200, r.text);
});

Given("a buyer who has bought a seat", async function (this: BookingWorld) {
  this.buyer = this.newBuyer();
  await this.newEvent(1, 2500);
  const r = await this.buy([this.seatIds[0]], "4242 4242 4242 4242");
  assert.equal(r.status, 201, r.text);
});

Given("a buyer who has bought a seat for ${float}", async function (this: BookingWorld, price: number) {
  this.buyer = this.newBuyer();
  await this.newEvent(1, cents(String(price)));
  const r = await this.buy([this.seatIds[0]], "4242 4242 4242 4242");
  assert.equal(r.status, 201, r.text);
});

Given("the buyer has cancelled the order", async function (this: BookingWorld) {
  const r = await call("POST", `/orders/${this.orderId}/cancel`, this.buyer);
  assert.equal(r.status, 200, r.text);
});

When("the buyer holds {int} of the seats", async function (this: BookingWorld, n: number) {
  this.chosen = this.seatIds.slice(0, n);
  this.last = await call("PUT", `/events/${this.eventId}/hold`, this.buyer, { seat_ids: this.chosen });
  assert.equal(this.last.status, 200, this.last.text);
});

When("the buyer tries to hold that seat", async function (this: BookingWorld) {
  this.last = await call("PUT", `/events/${this.eventId}/hold`, this.buyer, { seat_ids: this.chosen });
});

When("the buyer pays for them with the card {string}", async function (this: BookingWorld, card: string) {
  await this.buy(this.chosen, card);
});

When("the buyer pays for {int} of the seats with the card {string}", async function (this: BookingWorld, n: number, card: string) {
  await this.buy(this.seatIds.slice(0, n), card);
});

When("another buyer asks for that order", async function (this: BookingWorld) {
  this.last = await call("GET", `/orders/${this.orderId}`, OTHER_BUYER);
});

When("the buyer asks for an order that doesn't exist", async function (this: BookingWorld) {
  this.last = await call("GET", "/orders/987654321", this.buyer);
});

When("the buyer cancels the order", async function (this: BookingWorld) {
  this.last = await call("POST", `/orders/${this.orderId}/cancel`, this.buyer);
  assert.equal(this.last.status, 200, this.last.text);
});

When("the buyer cancels it again", async function (this: BookingWorld) {
  this.last = await call("POST", `/orders/${this.orderId}/cancel`, this.buyer);
});

Then("the order is placed", function (this: BookingWorld) {
  assert.equal(this.last?.status, 201, this.last?.text);
});

Then("the order total is ${float}", function (this: BookingWorld, total: number) {
  assert.equal(this.last?.body.total_cents, cents(String(total)));
});

Then("those seats are no longer for sale", async function (this: BookingWorld) {
  for (const seat of this.chosen) assert.equal(await this.forSale(seat), false, `seat ${seat} is still for sale`);
});

Then("that seat is still for sale", async function (this: BookingWorld) {
  assert.equal(await this.forSale(this.chosen[0] ?? this.seatIds[0]), true);
});

Then("the buyer is told it's held by someone else", function (this: BookingWorld) {
  assert.equal(this.last?.status, 409, this.last?.text);
  assert.match(this.last?.body.detail, /held by another buyer/);
});

Then("the order is refused with status {int}", function (this: BookingWorld, status: number) {
  assert.equal(this.last?.status, status, this.last?.text);
});

Then("the buyer is told {string}", function (this: BookingWorld, message: string) {
  assert.equal(this.last?.body.detail, message);
});

Then("they are told there's no such order", function (this: BookingWorld) {
  assert.equal(this.last?.status, 404, this.last?.text);
  assert.equal(this.last?.body.detail, "Order not found");
});

Then("the order is refunded ${float}", async function (this: BookingWorld, amount: number) {
  const order = await call("GET", `/orders/${this.orderId}`, this.buyer);
  assert.equal(order.body.status, "cancelled");
  assert.equal(order.body.refund_cents, cents(String(amount)));
});

Then("the cancel is refused with status {int}", function (this: BookingWorld, status: number) {
  assert.equal(this.last?.status, status, this.last?.text);
});
