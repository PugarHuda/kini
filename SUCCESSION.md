# If the maintainer is gone

What keeps Kini running on mainnet, what needs a person, and what happens when nobody comes. Written so that someone who has never touched Kini can take it over.

## Nothing breaks silently

Kini stores no status. Every page works the status out from the chain when it is read. If nobody looks after it, facts grow old and their claims turn **STALE**, which is what readers see. Nothing turns false by itself, and no coins are lost. `https://kini-live.vercel.app/api/health` answers 503 and names what is wrong.

## What runs by itself

| What | How long it lasts | Where to look |
|---|---|---|
| The two daily facts of `sources` (validators, registered names) | Job 5 on Lamplighter: 0.04 GNOT a run, two runs a day. 3.08 GNOT on 18 Dec 2026, so until about 25 Jan 2027 | `Balance(5)` on `r/g1zjumaghw5cgzhyj46eygvd452p6the6n56dppx/lamplighter/registry/v2` |
| The site | Vercel, deployed by hand from `web/` with `vercel --prod` | `/api/health` |
| A copy of the site | GitHub Pages, rebuilt on every push to `main` that touches `web/`. It reads the chain itself; badges and previews still need Vercel | https://pugarhuda.github.io/kini |
| The watch job | GitHub Actions, every 15 minutes in theory and late in practice. GitHub stops it after 60 days without a commit | `.github/workflows/watch.yml` |

## What needs a person

**Every two weeks or so: refresh the slow facts.** GovDAO, GnoSwap, validator fees and `names-open` are too heavy for the Lamplighter job. Their claims go stale 400,000 blocks (about 18 days) after the last refresh. Anyone may call `Refresh`, so this needs no key of ours:

```sh
for r in sources govern pools; do
  gnokey maketx call -pkgpath gno.land/r/nym-kiniapp001/$r/v0 -func Refresh \
    -gas-fee 100000ugnot -gas-wanted 80000000 -chainid gnoland-1 -remote https://rpc.gno.land:443 YOURKEY
done
```

A reader can do the same with "Read it again now" on an article.

**Before job 5 runs dry: fund it.** Anyone may send coins to a Lamplighter job:

```sh
gnokey maketx call -pkgpath gno.land/r/g1zjumaghw5cgzhyj46eygvd452p6the6n56dppx/lamplighter/registry/v2 \
  -func Fund -args 5 -send 1000000ugnot -gas-fee 100000ugnot -gas-wanted 5000000 \
  -chainid gnoland-1 -remote https://rpc.gno.land:443 YOURKEY
```

1 GNOT lasts about 12 days.

**Every 60 days: a commit**, or GitHub turns off the watch job. Any commit will do.

## What only the owner key can do

One key, `g15qvlxrwtsh86nwj5rwzdyyqlaxnkcewnujlzlx` (username `nym-kiniapp001`), owns `kini` and `lamp`. With it you can:

- choose the articles at the top of the front page (`kini.Pick`)
- stop the Lamplighter job and take back its balance (`lamp.Stop`), and post it again (`lamp.Start`)
- hand ownership over: `OfferOwnership(new)` from the old key, then `AcceptOwnership` from the new one. Nothing moves until the second step, so a wrong address costs nothing.

It cannot change or hide anyone's article, claim or fact, and it cannot move coins locked in `pledge` or bonded in `witness`. Those rules are in the code and nobody can change them. The articles that came with Kini belong to this key too: give someone else the right to edit them with `SetEditor`.

To stop depending on one person, move ownership to a multisig:

1. Make three keys, ideally on three devices, and join them two of three: `gnokey add multisig kini-admin -multisig key1 -multisig key2 -multisig key3 -threshold 2`
2. From the owner key, call `OfferOwnership(<multisig address>)` on `kini` and on `lamp`.
3. From the multisig, call `AcceptOwnership` on both: build the transaction with `-broadcast=false`, have two people sign it with `gnokey sign`, join the signatures with `gnokey multisign`, and send it with `gnokey broadcast`.

## Taking over without the key

Without the owner key you can still do everything above except picking articles and stopping the job. To carry Kini on under a new owner, deploy the packages again under your own namespace. Articles cannot move with them, because they belong to their authors. Point the site at the new realm in `web/lib/chain.js` and `web/index.html`, where the realm path is set per network.
