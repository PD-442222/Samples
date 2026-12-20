# Supply chain demo

A configuration-only variation of the `policy-01-policy-enforcement` sample. Three companies in a
chain (`oem`, `tier1`, `tier2`) each run the same connector. Each company offers its data only to
its direct partner. Nothing in the connector code is changed.

All data is made up. No data is transferred: as in the original sample, the handshake ends at the
contract agreement. Identity is mocked: each company simply declares its own name.

## What is in this folder

| Folder | Contents |
|---|---|
| `settings/` | One settings file per company: door numbers, name, self-declared label |
| `oem/`, `tier1/`, `tier2/` | That company's forms: `asset-*` (what it has), `rule-*` (who may use it), `offer-*` (asset + rule, on offer) |
| `requests/` | Forms a requesting company sends: catalogue requests and contract requests |
| `sample-records/` | One made-up record per data model, for reading only |

## Doors

| Company | Management door (own staff) | Protocol door (other connectors) |
|---|---|---|
| `oem` | 19193 | 19194 |
| `tier1` | 29193 | 29194 |
| `tier2` | 39193 | 39194 |

## Who offers what to whom

| Owner | Asset | Data model | Offered to |
|---|---|---|---|
| `oem` | `capacity-demand` | `capacity-plan` | `tier1` |
| `tier1` | `capacity-demand` | `capacity-plan` | `tier2` |
| `tier1` | `capacity-confirmation` | `capacity-plan` | `oem` |
| `tier1` | `supply-status` | `supply-status` | `oem` |
| `tier1` | `consolidated-tier2-status` | `supply-status` | `oem`, only after consent (test 4) |
| `tier2` | `capacity-confirmation` | `capacity-plan` | `tier1` |
| `tier2` | `supply-status` | `supply-status` | `tier1` |

The rule keeps the sample's wording, `location eq <name>`, because `location` is the only rule this
sample connector knows how to check. Read it as "the requester is `<name>`".

## 1. Build the connector once

Run all commands from the repository root.

```bash
./gradlew policy:policy-01-policy-enforcement:policy-enforcement-provider:build
```

## 2. Start the three connectors, each in its own terminal

Stop any connector from the original sample first (Control+C in its terminal); it uses the same doors.

Terminal 1, `oem`:

```bash
java -Dedc.fs.config=supply-chain-demo/settings/oem.properties -jar policy/policy-01-policy-enforcement/policy-enforcement-provider/build/libs/provider.jar
```

Terminal 2, `tier1`:

```bash
java -Dedc.fs.config=supply-chain-demo/settings/tier1.properties -jar policy/policy-01-policy-enforcement/policy-enforcement-provider/build/libs/provider.jar
```

Terminal 3, `tier2`:

```bash
java -Dedc.fs.config=supply-chain-demo/settings/tier2.properties -jar policy/policy-01-policy-enforcement/policy-enforcement-provider/build/libs/provider.jar
```

Wait for `Runtime ... ready` in each. Use a fourth terminal for everything below.

## 3. Set up each company's offers

Everything is held in memory, so repeat this section whenever a connector is restarted.

`tier2`: two assets, one rule, two offers.

```bash
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier2/asset-capacity-confirmation.json "http://localhost:39193/management/v4/assets" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier2/asset-supply-status.json "http://localhost:39193/management/v4/assets" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier2/rule-only-tier1.json "http://localhost:39193/management/v4/policydefinitions" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier2/offer-capacity-confirmation.json "http://localhost:39193/management/v4/contractdefinitions" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier2/offer-supply-status.json "http://localhost:39193/management/v4/contractdefinitions" | jq
```

`tier1`: four assets, two rules, three offers. The fourth offer is held back for test 4.

```bash
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/asset-capacity-demand.json "http://localhost:29193/management/v4/assets" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/asset-capacity-confirmation.json "http://localhost:29193/management/v4/assets" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/asset-supply-status.json "http://localhost:29193/management/v4/assets" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/asset-consolidated-tier2-status.json "http://localhost:29193/management/v4/assets" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/rule-only-tier2.json "http://localhost:29193/management/v4/policydefinitions" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/rule-only-oem.json "http://localhost:29193/management/v4/policydefinitions" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/offer-capacity-demand.json "http://localhost:29193/management/v4/contractdefinitions" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/offer-capacity-confirmation.json "http://localhost:29193/management/v4/contractdefinitions" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/offer-supply-status.json "http://localhost:29193/management/v4/contractdefinitions" | jq
```

`oem`: one asset, one rule, one offer.

```bash
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/oem/asset-capacity-demand.json "http://localhost:19193/management/v4/assets" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/oem/rule-only-tier1.json "http://localhost:19193/management/v4/policydefinitions" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/oem/offer-capacity-demand.json "http://localhost:19193/management/v4/contractdefinitions" | jq
```

## 4. Tests

Each contract request returns an `@id`. Put it in place of `PASTE-ID-HERE` in the check that
follows. If the state is neither `FINALIZED` nor `TERMINATED`, wait a few seconds and check again.

### Test 1: direct partner. `tier1` asks `tier2`. Expected: `FINALIZED`

```bash
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/requests/catalog-from-tier2.json "http://localhost:29193/management/v4/catalog/request" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/requests/contract-tier2-capacity-confirmation.json "http://localhost:29193/management/v4/contractnegotiations" | jq
curl -s -X GET -H "X-Api-Key: password" "http://localhost:29193/management/v4/contractnegotiations/PASTE-ID-HERE" | jq
```

### Test 2: skipping a tier. `oem` sends the same request to `tier2`. Expected: `TERMINATED`

```bash
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/requests/contract-tier2-capacity-confirmation.json "http://localhost:19193/management/v4/contractnegotiations" | jq
curl -s -X GET -H "X-Api-Key: password" "http://localhost:19193/management/v4/contractnegotiations/PASTE-ID-HERE" | jq
```

### Test 3: one tier up. `oem` asks `tier1` for its supply status. Expected: `FINALIZED`

```bash
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/requests/contract-tier1-supply-status.json "http://localhost:19193/management/v4/contractnegotiations" | jq
curl -s -X GET -H "X-Api-Key: password" "http://localhost:19193/management/v4/contractnegotiations/PASTE-ID-HERE" | jq
```

### Test 4: cross-tier consent

Before consent, `oem` looks at `tier1`'s catalogue. Expected: `consolidated-tier2-status` is not listed.

```bash
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/requests/catalog-from-tier1.json "http://localhost:19193/management/v4/catalog/request" | jq
```

`tier1` puts the consolidated data on offer. This stands for the supplier's consent having been given.

```bash
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/tier1/offer-consolidated-tier2-status.json "http://localhost:29193/management/v4/contractdefinitions" | jq
```

`oem` looks again and requests a contract. Expected: now listed, then `FINALIZED`.

```bash
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/requests/catalog-from-tier1.json "http://localhost:19193/management/v4/catalog/request" | jq
curl -s -X POST -H "Content-Type: application/json" -H "X-Api-Key: password" -d @supply-chain-demo/requests/contract-tier1-consolidated-tier2-status.json "http://localhost:19193/management/v4/contractnegotiations" | jq
curl -s -X GET -H "X-Api-Key: password" "http://localhost:19193/management/v4/contractnegotiations/PASTE-ID-HERE" | jq
```

## Limits of this demo

- The rule is checked when a contract is requested, not when the catalogue is browsed. In test 2
  `oem` can still see `tier2`'s offers; it cannot contract for them.
- Each company's name is self-declared in its settings file. Nothing verifies it.
- Consent in test 4 is a manual step. Nothing links the supplier's consent to the offer automatically.
- No record is delivered. The sample records are for reading only.

## Running all four tests in one go

With the three connectors running and section 3 done, this runs tests 1 to 4 and writes the outcome
to `supply-chain-demo/test-results.md`:

```bash
bash supply-chain-demo/run-tests.sh
```

It talks only to the connectors on this machine. Test 4 reads "listed" before consent if the consent
step has already been done since `tier1` last started; restart `tier1` and repeat its part of
section 3 to see it fresh.
