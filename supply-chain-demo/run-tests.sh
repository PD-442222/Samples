#!/usr/bin/env bash
#
# Runs the four tests described in README.md against the three running connectors
# (oem, tier1, tier2) and writes the outcome to supply-chain-demo/test-results.md.
#
# Run from anywhere:   bash supply-chain-demo/run-tests.sh
#
# It only talks to the connectors on this machine (localhost). It changes no files
# other than test-results.md. The one thing it creates in a connector is tier1's
# offer for the consolidated tier-2 data, which is the consent step of test 4.

set -u
cd "$(dirname "$0")/.." || exit 1

KEY="password"          # the demo key from the settings files
OEM=19193
TIER1=29193
TIER2=39193
DEMO=supply-chain-demo
OUT=$DEMO/test-results.md
DETAILS=$(mktemp)
PASSED=0
ROWS=""

post() {  # door, desk, form  -> reply
  curl -s -m 20 -X POST -H "Content-Type: application/json" -H "X-Api-Key: $KEY" \
    -d @"$DEMO/$3" "http://localhost:$1/management/v4/$2"
}

negotiate() {  # door, form  -> final negotiation record
  local reply id record state
  reply=$(post "$1" contractnegotiations "$2")
  id=$(echo "$reply" | jq -r 'if type == "object" then (."@id" // empty) else empty end' 2>/dev/null)
  if [ -z "$id" ]; then
    echo "$reply"
    return
  fi
  record=""
  for _ in $(seq 1 30); do
    record=$(curl -s -m 20 -X GET -H "X-Api-Key: $KEY" \
      "http://localhost:$1/management/v4/contractnegotiations/$id")
    state=$(echo "$record" | jq -r '.state // empty' 2>/dev/null)
    case "$state" in FINALIZED | TERMINATED) break ;; esac
    sleep 1
  done
  echo "$record"
}

state_of() {  # negotiation record -> state word
  local s
  s=$(echo "$1" | jq -r 'if type == "object" then (.state // empty) else empty end' 2>/dev/null)
  echo "${s:-NO-STATE}"
}

summary_of() {  # negotiation record -> the lines worth reading
  echo "$1" | jq '{state, assetId, counterPartyId, contractAgreementId, errorDetail}' 2>/dev/null || echo "$1"
}

listed() {  # door, catalogue form, asset id  -> listed | absent
  local reply
  reply=$(post "$1" catalog/request "$2")
  if echo "$reply" | jq -e --arg a "$3" '[.dataset] | flatten | map(."@id") | index($a) != null' >/dev/null 2>&1; then
    echo "listed"
  else
    echo "absent"
  fi
}

record() {  # test name, expected, actual, detail text
  local result="FAIL"
  if [ "$2" = "$3" ]; then
    result="PASS"
    PASSED=$((PASSED + 1))
  fi
  ROWS="$ROWS| $1 | $2 | $3 | $result |"$'\n'
  {
    echo "### $1"
    echo
    echo '```'
    echo "$4"
    echo '```'
    echo
  } >>"$DETAILS"
}

# Are the three connectors answering?
REACH=""
for pair in "oem:$OEM" "tier1:$TIER1" "tier2:$TIER2"; do
  name=${pair%%:*}
  door=${pair##*:}
  code=$(curl -s -m 10 -o /dev/null -w "%{http_code}" -X POST -H "Content-Type: application/json" \
    -H "X-Api-Key: $KEY" -d @"$DEMO/requests/catalog-from-$name.json" \
    "http://localhost:$door/management/v4/catalog/request")
  REACH="$REACH$name=$code "
done

# Test 1: direct partner. tier1 asks tier2.
r=$(negotiate $TIER1 requests/contract-tier2-capacity-confirmation.json)
record "1 Direct partner: tier1 asks tier2" "FINALIZED" "$(state_of "$r")" "$(summary_of "$r")"

# Test 2: skipping a tier. oem sends the same request to tier2.
r=$(negotiate $OEM requests/contract-tier2-capacity-confirmation.json)
record "2 Skipping a tier: oem asks tier2" "TERMINATED" "$(state_of "$r")" "$(summary_of "$r")"

# Test 3: one tier up. oem asks tier1 for its supply status.
r=$(negotiate $OEM requests/contract-tier1-supply-status.json)
record "3 One tier up: oem asks tier1" "FINALIZED" "$(state_of "$r")" "$(summary_of "$r")"

# Test 4: cross-tier consent.
before=$(listed $OEM requests/catalog-from-tier1.json consolidated-tier2-status)
consent=$(post $TIER1 contractdefinitions tier1/offer-consolidated-tier2-status.json)
after=$(listed $OEM requests/catalog-from-tier1.json consolidated-tier2-status)
r=$(negotiate $OEM requests/contract-tier1-consolidated-tier2-status.json)
record "4 Consent: before, after, contract" "absent, listed, FINALIZED" "$before, $after, $(state_of "$r")" \
  "Offer before consent: $before
Consent step reply: $consent
Offer after consent: $after
$(summary_of "$r")"

{
  echo "# Test results"
  echo
  echo "RESULT: $PASSED of 4 passed"
  echo
  echo "Run at $(date -u '+%Y-%m-%d %H:%M UTC'). Connectors answering (200 is good): $REACH"
  echo
  echo "| Test | Expected | Actual | Result |"
  echo "|---|---|---|---|"
  printf '%s' "$ROWS"
  echo
  echo "Test 4 shows 'listed' before consent if the consent step was already done since tier1 last started."
  echo
  echo "## Details"
  echo
  cat "$DETAILS"
} >"$OUT"
rm -f "$DETAILS"

cat "$OUT"
