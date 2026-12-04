# booking-bdd

The booking platform's rules written so anyone can read them, then run as tests.

- **Cucumber.** [`features/`](features) states the rules in plain English (Gherkin): buying seats, holds, refused cards, private orders, cancelling. Each scenario runs against the real booking API ([api-performance-lab](https://github.com/Kurtis-H/api-performance-lab)).
- **The same scenarios in Robot Framework and Karate,** so the three can be compared on the same work.
- **WireMock in the middle.** The API and the web app ([booking-web](https://github.com/Kurtis-H/booking-web)) reach the API through WireMock, which passes every request through except the fault a scenario switches on: an API that's down, slow, or answers with a broken body.
- **Proof.** WireMock also plays a broken API that shows any order to any buyer. Each suite must fail its privacy scenario against it, and only that one.

## What it found

**A double click on Buy placed two orders, and in the shop charged the card twice.** The web scenario slows `POST /orders` by 3 seconds in WireMock, double-clicks Buy, then asks WireMock how many orders reached the API:

| Page | Orders that reached the API | What happened |
|---|---|---|
| An event's seats | 2, 2 ms apart | The first was placed; the second was refused, because its seats were taken |
| The shop (a poster) | 2 | **Both were placed: two orders, two charges** |

The button was disabled while an order was pending, but `disabled` only takes effect when React re-renders, and both clicks landed first. Fixed in booking-web by guarding the click with a ref that changes at once ([booking-web#48](https://github.com/Kurtis-H/booking-web/pull/48)), with a unit test that fails without it. The API has no idempotency key yet, so a retried request or a second tab can still buy twice; that's a follow-up.

## The scenarios

| Feature | Scenarios |
|---|---|
| [Buying seats](features/api/buying.feature) | Hold two seats and buy them (total from the server, seats no longer for sale). A seat someone else holds can't be held. A declined card, insufficient funds and a processor outage each give their own message and sell nothing. |
| [Orders are private](features/api/privacy.feature) | Another buyer gets 404 for your order, the same as for one that doesn't exist. |
| [Cancelling](features/api/cancelling.feature) | Cancelling refunds in full and frees the seats; a second cancel is refused and refunds nothing more. |
| [Checkout when the API misbehaves](features/web/checkout-faults.feature) | In real Chrome: the API down (503), a slow API and a double click, a body that isn't JSON, and a double click in the shop. |

```gherkin
Scenario Outline: When a card doesn't go through, the buyer is told why and nothing is sold
  Given a buyer
  And an event with 2 seats at $25.00 each
  When the buyer pays for 1 of the seats with the card "<card>"
  Then the order is refused with status <status>
  And the buyer is told "<message>"
  And that seat is still for sale
```

## Three ways to write the same tests

The API scenarios exist three times, against the same API through the same WireMock:

| | Cucumber (Gherkin + TypeScript) | Robot Framework | Karate |
|---|---|---|---|
| Where | [`features/`](features) | [`robot/`](robot) | [`karate/`](karate) |
| Who reads it | Anyone: the feature files are plain English; steps are code | Testers: keyword tables, no general-purpose code | Developers and testers: HTTP built into the language |
| Lines (non-blank) | 60 of Gherkin + 213 of steps and setup | 135 | 191 |
| Run time, 9 scenarios, local | about 1.0 s | about 1.1 s | runs in CI only (Maven) |
| Best at | Rules a product owner signs off; the same steps drive the API and a browser | Readable suites without much code; strong reporting | API tests with the least glue: requests, matching and data in one file |
| Weakest at | Two layers to maintain, and step text must match exactly | Logic gets awkward (loops, data shaping) | Browser testing is possible but not its strength |

Each suite keeps to its own buyers (Cucumber 1 to 50, Robot 51 to 58, Karate signs up a new account per scenario, confirming it with the link the API emails to a Mailpit inbox), so they can run side by side.

## Proof each suite catches a bug

`scripts/prove.sh` loads [`wiremock/leak.json`](wiremock/leak.json) into WireMock: an API that returns any order to `key-user-59`, as if its ownership check were broken. Each suite must fail, and only on "Another buyer can't see an order":

```
caught   cucumber: only "Another buyer can't see an order" failed
caught   robot: only "Another buyer can't see an order" failed
caught   karate: only "Another buyer can't see an order" failed
```

(Cucumber and Robot measured locally; Karate in CI.)

## Run it

```bash
# api-performance-lab, Postgres running:
python -m app.seed --events 30 --seats 40 --users 60 --demo-keys
RATE_LIMIT_PER_MINUTE=0 SIGNUPS_PER_HOUR=0 FLAGS_REFRESH_SECONDS=1 \
  SMTP_HOST=localhost SMTP_PORT=1025 uvicorn app.main:app --port 8000   # Karate reads sign-up links from Mailpit (:8025)

# here:
npm ci
npm run wiremock &      # WireMock on :8080
curl -X POST localhost:8080/__admin/mappings -d @wiremock/pass-through.json

# booking-web, for the web scenarios:
npm run build && API_URL=http://127.0.0.1:8080 npx vite preview --host 127.0.0.1 --port 4173

npm run api             # Cucumber, API
npm run web             # Cucumber, web (Google Chrome)
robot robot/            # pip install -r robot/requirements.txt
(cd karate && mvn test) # Java 21
bash scripts/prove.sh   # each suite catches the planted leak
```

`KEEP_WIREMOCK=1` keeps WireMock's request journal after a scenario: `curl localhost:8080/__admin/requests`.

## Limits

- WireMock's faults are on `POST /orders` only. Others (a slow seat list, a flaky sign-in) would follow the same pattern.
- The three suites cover the same nine API scenarios; the web scenarios are Cucumber only.
- One planted bug proves the suites aren't empty, not that they're complete. The pentest ([booking-pentest](https://github.com/Kurtis-H/booking-pentest)) and the API's own tests go much further.
