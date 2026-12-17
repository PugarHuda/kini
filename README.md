<img src="web/icon.svg" alt="" width="72">

# Kini

**Articles that know when they stop being true.**

An article says a coffee costs 25000. The shop raises the price. The article now reads *NO LONGER TRUE*, in the same transaction, and nobody edited it.

Kini ("now" in Indonesian) ties the claims in an article to data that gno.land realms report about themselves. Documentation, governance notes and market pages go out of date silently. On Kini they say so.

![An article with one claim struck out and corrected](docs/web.png)

## Try it

Live on mainnet since 16 December 2026, as `v0`. The Onyx testnet has the same code as `v5`, and `lamp` as `v6`; `v0` to `v4` there are earlier versions.

| | Link |
|---|---|
| Live reader | https://kini-live.vercel.app (a copy at https://pugarhuda.github.io/kini, for when Vercel is down) |
| App on gno.land | https://gno.land/r/nym-kiniapp001/kini/v0 |
| Demo shop | https://gno.land/r/nym-kiniapp001/cafe/v0 |
| Break an article yourself | https://kini-live.vercel.app/#8 |
| What holds right now, claim by claim | https://kini-live.vercel.app/#status |
| What changed, and what was true once | https://kini-live.vercel.app/#log |
| Check your own text against the chain | https://kini-live.vercel.app/#check |
| Proof, transaction by transaction | [PROOF.md](PROOF.md) |
| Feed of changes | https://kini-live.vercel.app/api/feed |
| The testnet copy, where trying things is free | https://kini-live.vercel.app/?net=onyx |

**In two minutes, with no wallet:** open [article 8](https://kini-live.vercel.app/#8), choose "Watch how this article changed" and press Play. You see a claim break, its conclusion fall and its paragraph get struck out, block by block. Then open the [number itself](https://kini-live.vercel.app/#f/2) and type 11 under "What if it changed?": the page works out which claims would fall, before anybody touches the chain.

**With a wallet, in thirty seconds:** open [article 8](https://kini-live.vercel.app/#8), set the sandbox number to 11, and watch its claim break, its conclusion fall and its paragraph get struck out. Set it back to 7.

**Also with a wallet:** open the demo shop, choose "Raise it to 30000", and reload the article about coffee. Then try to order in the [office](https://gno.land/r/nym-kiniapp001/office/v0): it refuses, because its own document is no longer true. The live reader has buttons for both.

## How it works

```
 cafe.SetPrice(30000)
   └─ kini.Record("coffee-price", "30000")     the shop reports its own fact

 Render("a/1")
   └─ claim.Evaluate(30000, "is", 25000)  →  NO LONGER TRUE
```

- A **fact** belongs to the realm that reported it. Its key is `<realm path>:<name>`, taken from the caller, so no wallet and no other realm can write it.
- A **claim** is a sentence plus a check: `is`, `is-not`, `at-least` or `at-most`, and an optional maximum age in blocks. `within` checks a range such as `98..102`. A check compares a fact with a value, or with another fact, such as reserves with supply. A **deadline** holds until a date.
- **Live text**: write `{{<fact key>}}` in an article and readers see the value of that fact now. Every claim also says since which block it has been true, or when it stopped.
- **Paragraphs that strike themselves out**: write `[claim 2]` in a paragraph and it is crossed out, with the reason, while claim 2 is not TRUE. This works on gno.land and in the live reader. Numbers are not the only thing that goes out of date; sentences do too.
- **Editors**: an author can let others change an article, and take that back. Only the author chooses them.
- **History**: every version of the text, with what changed, is read back from the transactions themselves. An author can edit, but each version shows up, or a warning that one is missing.
- A **conclusion** rests on other claims, in any article by any author. When one of them breaks, every conclusion above it becomes UNSUPPORTED. It never becomes false: it may still be right, but nothing supports it. Write `!1.2` for a claim that must not hold. For the same reason, "this conclusion does not hold" is never proven.
- A **fact page** lists everything that depends on it, through every level of conclusions. An article names the root cause, and `?at=<block>` shows how its claims stood earlier. [SPEC.md](SPEC.md) has every rule as a tested table.
- **How close it is**: each claim says how far its value can move before it breaks, and a fact can be tried with another value to see what would fall.
- The **status is never stored**. It is worked out from the fact on every read, so it cannot lag behind the data. Old data is called STALE, not TRUE.

| Package | What it does |
|---|---|
| `p/nym-kiniapp001/claim/v0` | The rules, as a pure package. Compares decimals exactly, without floats. |
| `r/nym-kiniapp001/kini/v0` | Facts, articles and pages |
| `r/nym-kiniapp001/cafe/v0` | The demo shop |
| `r/nym-kiniapp001/sandbox/v0` | One number that anyone may change, to break an article on purpose |
| `r/nym-kiniapp001/office/v0` | Publishes its terms as an article and refuses orders when they stop being true |

These realms bring facts in. Anyone can call them, and none needs a server:

| Package | What it does |
|---|---|
| `r/nym-kiniapp001/sources/v0` | Validators, registered names, whether names are open, wrapped GNOT |
| `r/nym-kiniapp001/govern/v0` | GovDAO: votes per tier, proposals, who may use `maketx run`, which code runs it, what a validator pays |
| `r/nym-kiniapp001/derive/v0` | A new fact from two others, such as a percentage. It refuses old inputs |
| `r/nym-kiniapp001/pools/v0` | GnoSwap: pool size, price, four fees, which code runs it |
| `r/nym-kiniapp001/neighbours/v0` | Numbers from realms of other teams: Guildhall, Ariadne, Bellcote, and the level of the Rhine from Almanac. On the testnet so far, see [article 14](https://kini-live.vercel.app/?net=onyx#14) |
| `r/nym-kiniapp001/panel/v0` | Several people report a number; the median becomes the fact |
| `r/nym-kiniapp001/witness/v0` | One person reports something, with a bond, a challenge period, and 1, 3 or 5 judges named up front |
| `r/nym-kiniapp001/lamp/v0` | A paid job on [Lamplighter](https://gno.land/r/g1zjumaghw5cgzhyj46eygvd452p6the6n56dppx/lamplighter/registry/v2), a scheduler by another team, that refreshes one of two facts every 12 hours. Readers can refresh any fact themselves with one button |

And these build on it:

| | What it does |
|---|---|
| `r/nym-kiniapp001/pledge/v0` | Locks coins that are paid out once a claim becomes true, or returned |
| `r/nym-kiniapp001/notes/v0` | Reader notes, shown only when people who disagree elsewhere both find them useful |
| `web/index.html` | A live reader in static files with no dependencies. It can also write, through Adena |
| `web/api` | A badge, an embeddable card, share links with a preview in the status colour, a feed, a check for scripts, a health check, ClaimReview data and an MCP server |
| `web/embed.js` | Puts a live mark behind any sentence on any website |
| `action.yml` | A GitHub Action that fails when a claim breaks |
| `cli` | The same from a terminal, plus a check of plain sentences that can correct them, a new realm to start from, a monitor, and proofs |
| `extension` | A browser extension that marks sentences on docs.gno.land |
| `vscode` | Shows the status of a badge while you edit Markdown |
| `examples` | Two small realms to copy from: one reports a fact, one stops when its terms break |

## Use it from your realm

Start with a realm that works, with its test:

```sh
npx github:PugarHuda/kini new gno.land/r/<your name>/shop/v0 price
```

Or add it to one you have. Report a fact, one line where your value changes:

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
kini.Require(1, 2) // panics, and so undoes the transaction, unless claim 1.2 is TRUE
```

`kini.Status(1, 2)` returns the status instead, if you want to decide yourself.

`office` is a working example. It publishes its terms when it is deployed, so the realm is the author and no wallet can rewrite them. Then it checks them before every order.

The same line works in a GovDAO proposal. A vote takes days, and the reason for it can be gone by the time it passes:

```go
func(cur realm) error {
	kini.Require(12, 1) // do nothing if the reason no longer holds
	// ... the change itself ...
}
```

Programs can read `json` (20 articles a page, then `json?page=2`), `json/<article>` (also with `?at=<block>`), `json/f` and `json/f/<fact>` through `vm/qrender`.

To explain a change, use `kini.RecordWithNote(cross(cur), "coffee-price", "30000", "beans got dearer")`.

## Put a badge on your page

```md
[![Kini](https://kini-live.vercel.app/api/badge?a=7)](https://kini-live.vercel.app/#7)
```

[![Kini](https://kini-live.vercel.app/api/badge?a=7)](https://kini-live.vercel.app/#7) shows the worst status among the claims of article 7. Add `&c=1` for a single claim.

Where a badge does not fit, such as a blog, embed a live card:

```html
<iframe src="https://kini-live.vercel.app/api/card?a=7" width="100%" height="220" style="border:0" title="Kini"></iframe>
```

To mark single sentences on your own site, such as a docs page, name the claim behind each:

```html
<span data-kini="11.2">A signing key can be replaced every 600 blocks</span>
<script src="https://kini-live.vercel.app/embed.js" async></script>
```

To post an article on social media, share `https://kini-live.vercel.app/s/7`. Its preview shows the status in colour.

## Fail a build when a claim breaks

Put a badge in your README, then let GitHub check it. The job fails when a claim behind any badge in the file is no longer true:

```yaml
on:
  schedule:
    - cron: '17 6 * * *' # a claim can break without a commit
jobs:
  docs:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: PugarHuda/kini@main
        with:
          files: README.md docs/setup.md
```

The workflow in this repository also opens an issue when its daily run finds a broken claim, the way Dependabot does for old dependencies.

Other scripts can call `https://kini-live.vercel.app/api/check?a=2`, which answers 200 if every claim is TRUE and 409 if not.

## From a terminal

```sh
npx github:PugarHuda/kini check README.md        # badges whose claim broke
npx github:PugarHuda/kini lint docs/*.md         # sentences that contradict a fact on chain, and a score
npx github:PugarHuda/kini lint --fix docs/*.md   # corrects the number where nothing is left to guess
npx github:PugarHuda/kini stats                  # who uses Kini, without our own wallet
npx github:PugarHuda/kini watch --state s.json   # what changed since the last run
npx github:PugarHuda/kini prove 8 > proof.json   # every version of an article, with Merkle proofs
npx github:PugarHuda/kini verify proof.json      # check them offline
```

`lint` matches words and numbers without an AI model. It misses things and can be wrong, so a person decides. `check` and `lint` also work with [pre-commit](https://pre-commit.com).

To be told when a claim breaks, copy [`watch.yml`](.github/workflows/watch.yml) and set the secret `KINI_WEBHOOK` to a Slack or Discord webhook. It also warns before the facts stop being refreshed. GitHub starts such jobs late when it is busy, so for something stricter point an uptime monitor at [`/api/health`](https://kini-live.vercel.app/api/health), which answers 503 when a claim is stale or about to be, or when the refresh job is in trouble. Readers who prefer Telegram or Discord find a link to [Bellcote](https://bellcote.vercel.app), by another team, on every article.

`verify` works out the hash of the block from the transaction upwards. It proves that a text was published in that block if you trust the block hash, which you can compare with any explorer. It does not prove a status, because the chain does not sign the pages of a realm.

## Let an AI assistant check first

```sh
claude mcp add --transport http kini https://kini-live.vercel.app/api/mcp
```

The assistant can then look up a claim about gno.land before it repeats it, or pass a whole text to `check_text`. The server only reads and needs no account.

## How it differs

| | Checks a sentence against | Says when it stops being true | Who decides |
|---|---|---|---|
| **Kini** | Data on gno.land, at the moment of reading | Yes, by itself, and keeps the moment it changed | The chain |
| Docs tied to code, such as Swimm | The source code it quotes | When the quoted code changes, in CI | A person updates the doc |
| "Last updated" dates on docs pages | Nothing | No: it only says when someone last edited | A person |
| Fact checks published as ClaimReview | What a reviewer found | No: a verdict holds from the day it is written | The reviewer |
| Almanac on gno.land | (It is a source, not a checker: keepers post readings from outside the chain) | | Its keepers |

Kini and Almanac fit together: `neighbours` reads the Rhine level from Almanac, so a claim can rest on it.

## Why Gno

- The article, the check and the data live in one program. Realms call each other directly, so a price change and its effect on an article are one atomic step, with no indexer and no oracle.
- `cur.Previous()` tells Kini which realm is speaking, so a fact cannot be forged under another realm's name.
- Every fact links to the source code of the realm behind it, which is readable on chain.

## Limits

- Kini proves **which realm** reported a value, not that the realm is honest. Read the code behind a fact before you trust it.
- It knows nothing outside gno.land unless a realm reports it. The Rhine level comes from Almanac, so it is as good as Almanac's keepers.
- "What if" and the distance to breaking are worked out in the browser with a copy of the rules. Tests hold that copy against the tables in [SPEC.md](SPEC.md).
- `lint --fix` only touches a sentence that says a fact is exactly one number, and has that number once. Read the diff.
- A fact is as fresh as its last report. Claims that need fresh data should set a maximum age.
- `witness` facts are only as good as the judges, whom the author names up front. They can be friends of the author, so look at who they are. Nobody is drawn at random, because Gno gives a realm no number that nobody can predict: whoever sends the drawing could repeat it until it suits them. Bonds are capped at 10 GNOT.
- `panel` facts are only as good as the members, who are chosen by whoever creates the panel.
- `pledge` pays when the claim says so. A dishonest source, or the author of the claim, can decide the outcome.
- `notes` asks writers and raters for a registered name and a deposit of 0.5 GNOT. Somebody who can lock enough coins can still stage a disagreement.
- Gas and storage prices cannot be checked: only `r/sys/params` can read them, and it does not pass them on.
- The GnoSwap price is the price at that moment. One large swap can move it.
- The code has tests, also on random sequences of calls, and two AI-assisted security reviews, but no independent audit.

## Design choices

- **Sources push, Kini never pulls.** Accepting checker objects from other realms would run strangers' code inside a Kini transaction, which the Gno security guide advises against. Kini calls no outside code.
- **No token and no voting in the core.** Data decides a status, not a vote. Bonds and ratings live in separate realms that the core does not know about.
- **No circles.** A conclusion can only rest on claims that already exist, and claims never change, so a loop cannot be built. It can rest on at most 10 claims, counting what those rest on, which bounds the work of reading a page.
- **Two steps to change the owner.** The owner of `kini` can only choose the articles on top of the front page, and the owner of `lamp` can stop the job. Both can be handed to a multisig, which has to accept. No other realm of Kini has an owner at all. Today one key holds both, `g15qvlxrwtsh86nwj5rwzdyyqlaxnkcewnujlzlx`; moving them to a multisig is the next step.
- **Bounded storage.** A fact keeps its last 30 changes; the full history of an article's text is in its transactions. Measured locally, a price change after the first locks about 0.05 GNOT until the history is full, and a claim about 0.1 to 0.2 GNOT.

The idea of tying each statement in a document to a check is also discussed for the Go specification of Gno in [gnolang/gno#1125](https://github.com/gnolang/gno/issues/1125). Kini applies it to live data on chain.

## Costs

Measured on the testnet, where gas costs 1 ugnot per 1000 and the whole fee asked for is charged:

| Call | Gas used |
|---|---|
| A fact changes, such as `sandbox.Set` | about 15 million |
| Refresh one fact from `sources` or `govern` | 10 to 16 million |
| Refresh one GnoSwap fact | 16 to 26 million |
| A Lamplighter run of the lamp | about 20 million |
| A conclusion on five claims | about 14 million |
| Deploying all fourteen packages and the sample articles | about 45 GNOT in fees and storage |

## Develop

Needs the Gno tools at v1.9.0 and a checkout of [gnolang/gno](https://github.com/gnolang/gno) at the same tag.

```sh
export GNOROOT=/path/to/gno
scripts/test.sh            # lint and test; pools and lamp need packages from the chain
npm ci --prefix web        # only for the preview pictures
node web/lib/check.mjs     # check the web parts
node cli/check.mjs         # check the command line tool
node scripts/e2e.mjs       # the site in a real browser (needs playwright)
gnodev local               # run it at http://127.0.0.1:8888
KEY=... CHAIN=dev REMOTE=127.0.0.1:26657 scripts/seed.sh   # add the sample articles
```

Open `web/index.html?net=local` through any static file server to read the local chain.

To keep it running, or to take it over, see [SUCCESSION.md](SUCCESSION.md). To deploy, see `scripts/deploy.sh`. It needs a registered name, which anyone can get: [![Kini](https://kini-live.vercel.app/api/badge?a=6&c=2)](https://kini-live.vercel.app/#6)

## Licence

MIT. Built with AI assistance (Claude Code).
