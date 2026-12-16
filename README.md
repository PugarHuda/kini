# Kini

**Articles that know when they stop being true.**

An article says a coffee costs 25000. The shop raises the price. The article now reads *NO LONGER TRUE*, in the same transaction, and nobody edited it.

Kini ("now" in Indonesian) ties the claims in an article to data that gno.land realms report about themselves. Documentation, governance notes and market pages go out of date silently. On Kini they say so.

![An article with one claim struck out and corrected](docs/web.png)

## Try it

Live on the Onyx testnet since 16 December 2026. The mainnet link starts working after the mainnet deployment.

The testnet realms under `v0` run the first version. They do not have conclusions, `office` or `pools` yet.

| | Link |
|---|---|
| Live reader | https://kini-live.vercel.app |
| App (testnet) | https://onyx.testnets.gno.land/r/nym-kiniapp001/kini/v0 |
| Demo shop | https://onyx.testnets.gno.land/r/nym-kiniapp001/cafe/v0 |
| App (mainnet) | https://gno.land/r/nym-kiniapp001/kini/v0 |

**In two minutes, with no wallet:** open the app, pick an article, then open a fact to see its history and the source code of the realm that reported it.

**With a wallet:** open the demo shop, choose "Raise it to 30000", and reload the article about coffee. On mainnet, also try to order in the [office](https://gno.land/r/nym-kiniapp001/office/v0): it refuses, because its own document is no longer true.

## How it works

```
 cafe.SetPrice(30000)
   └─ kini.Record("coffee-price", "30000")     the shop reports its own fact

 Render("a/1")
   └─ claim.Evaluate(30000, "is", 25000)  →  NO LONGER TRUE
```

- A **fact** belongs to the realm that reported it. Its key is `<realm path>:<name>`, taken from the caller, so no wallet and no other realm can write it.
- A **claim** is a sentence plus a check: `is`, `is-not`, `at-least` or `at-most`, and an optional maximum age in blocks.
- A **conclusion** rests on other claims, in any article by any author. When one of them breaks, every conclusion above it becomes UNSUPPORTED. It never becomes false: it may still be right, but nothing supports it.
- The **status is never stored**. It is worked out from the fact on every read, so it cannot lag behind the data. Old data is called STALE, not TRUE.

| Package | What it does |
|---|---|
| `p/nym-kiniapp001/claim/v0` | The rules, as a pure package. Compares decimals exactly, without floats. |
| `r/nym-kiniapp001/kini/v0` | Facts, articles and pages |
| `r/nym-kiniapp001/sources/v0` | Reports facts for realms that do not know Kini: validators, registered names, wrapped GNOT |
| `r/nym-kiniapp001/pools/v0` | Reports GnoSwap facts: GNOT in the GNOT/GNS pool, and the withdrawal fee |
| `r/nym-kiniapp001/cafe/v0` | The demo shop |
| `r/nym-kiniapp001/office/v0` | Publishes its terms as an article and refuses orders when they stop being true |
| `web/index.html` | A live reader in one static file, with no dependencies and no server |

## Use it from your realm

Report a fact, one line where your value changes:

```go
import "gno.land/r/nym-kiniapp001/kini/v0"

func SetPrice(cur realm, price int) {
	// ... your own checks and state ...
	kini.Record(cross(cur), "coffee-price", strconv.Itoa(price))
}
```

`Record` never panics. If it refuses a value it returns `false` and changes nothing, so reporting cannot break your own function.

Act on a claim:

```go
if kini.Status(1, 2) != "TRUE" {
	panic("the documented assumption no longer holds")
}
```

`office` is a working example. It publishes its terms when it is deployed, so the realm is the author and no wallet can rewrite them. Then it checks them before every order.

Programs and AI agents can read `json` and `json/<article>` through `vm/qrender`.

## Why Gno

- The article, the check and the data live in one program. Realms call each other directly, so a price change and its effect on an article are one atomic step, with no indexer and no oracle.
- `cur.Previous()` tells Kini which realm is speaking, so a fact cannot be forged under another realm's name.
- Every fact links to the source code of the realm behind it, which is readable on chain.

## Limits

- Kini proves **which realm** reported a value, not that the realm is honest. Read the code behind a fact before you trust it.
- It knows nothing outside gno.land unless a realm reports it.
- A fact is as fresh as its last report. Claims that need fresh data should set a maximum age.
- The code has tests but no independent audit.

## Design choices

- **Sources push, Kini never pulls.** Accepting checker objects from other realms would run strangers' code inside a Kini transaction, which the Gno security guide advises against. Kini calls no outside code.
- **No token, payments or voting.** Data decides a status, not a vote.
- **No circles.** A conclusion can only rest on claims that already exist, and claims never change, so a loop cannot be built. It can rest on at most 10 claims, counting what those rest on, which bounds the work of reading a page.
- **Bounded storage.** A fact keeps its last 10 changes. Measured locally, a price change after the first locks about 0.05 GNOT until the history is full, and a claim about 0.1 to 0.2 GNOT.

The idea of tying each statement in a document to a check is also discussed for the Go specification of Gno in [gnolang/gno#1125](https://github.com/gnolang/gno/issues/1125). Kini applies it to live data on chain.

## Develop

Needs the Gno tools at v1.9.0 and a checkout of [gnolang/gno](https://github.com/gnolang/gno) at the same tag.

```sh
export GNOROOT=/path/to/gno
scripts/test.sh            # lint and test all packages except pools, which needs GnoSwap
gnodev local               # run it at http://127.0.0.1:8888
KEY=... CHAIN=dev REMOTE=127.0.0.1:26657 scripts/seed.sh   # add the sample articles
```

Open `web/index.html?net=local` through any static file server to read the local chain.

To deploy, see `scripts/deploy.sh`.

## Licence

MIT. Built with AI assistance (Claude Code).
