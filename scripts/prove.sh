#!/usr/bin/env bash
# Prove each suite catches a real bug: WireMock plays an API whose ownership
# check is broken (wiremock/leak.json shows any order to key-user-59). Each
# suite must fail its privacy scenario, and only that one.
# Needs the stack running: the API behind WireMock on :8080 (see README).
set -uo pipefail
cd "$(dirname "$0")/.."
WM=${WIREMOCK_URL:-http://127.0.0.1:8080}
EXPECTED="Another buyer can't see an order"
missed=0

with_leak() {
  curl -sf -X POST "$WM/__admin/reset" >/dev/null
  curl -sf -X POST "$WM/__admin/mappings" -H 'Content-Type: application/json' -d @wiremock/leak.json >/dev/null
  curl -sf -X POST "$WM/__admin/mappings" -H 'Content-Type: application/json' -d @wiremock/pass-through.json >/dev/null
}
clean() {
  curl -sf -X POST "$WM/__admin/reset" >/dev/null
  curl -sf -X POST "$WM/__admin/mappings" -H 'Content-Type: application/json' -d @wiremock/pass-through.json >/dev/null
}
verdict() { # suite, exit code, failing scenario names (one per line)
  local suite=$1 code=$2 failed=$3
  if [ "$code" -ne 0 ] && [ "$failed" = "$EXPECTED" ]; then
    echo "caught   $suite: only \"$EXPECTED\" failed"
  else
    echo "MISSED   $suite: exit $code, failed: ${failed:-nothing}"
    missed=$((missed + 1))
  fi
}

# Cucumber resets WireMock before each scenario, so it's told to put the leak back.
PLANTED_LEAK=1 NODE_OPTIONS="--import tsx" npx cucumber-js --format json:reports/prove-cucumber.json --format summary >/dev/null 2>&1
code=$?
failed=$(node -e '
  const r = require("./reports/prove-cucumber.json");
  const names = new Set();
  for (const f of r) for (const s of f.elements) if (s.steps.some((st) => st.result.status === "failed")) names.add(s.name);
  console.log([...names].join("\n"));')
verdict cucumber "$code" "$failed"

with_leak
"${ROBOT:-robot}" --outputdir reports/prove-robot --console none robot/ >/dev/null 2>&1
code=$?
failed=$(python3 -c '
import xml.etree.ElementTree as ET
root = ET.parse("reports/prove-robot/output.xml").getroot()
print("\n".join(t.get("name") for t in root.iter("test") if t.find("status").get("status") == "FAIL"))')
verdict robot "$code" "$failed"

if command -v mvn >/dev/null && [ "${SKIP_KARATE:-0}" != 1 ]; then
  with_leak
  (cd karate && mvn -B -q test -Dapi.url="$WM" >/dev/null 2>&1)
  code=$?
  failed=$(python3 -c '
import glob, json
names = set()
for path in glob.glob("karate/target/karate-reports/**/*.json", recursive=True) + glob.glob("karate/target/karate-reports/**/*.karate-json.txt", recursive=True):
    try:
        data = json.load(open(path))
    except Exception:
        continue
    for s in data.get("scenarioResults", []):
        if s.get("failed"):
            names.add(s.get("name"))
print("\n".join(sorted(names)))')
  verdict karate "$code" "$failed"
fi

clean
exit $missed
