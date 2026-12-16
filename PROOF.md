# Proof

Every claim in the README that something works on chain, with the transaction that shows it. All of these are on the Onyx testnet (`onyx-1`), where the code ran before mainnet. Look a hash up in any Onyx explorer, or read the realm pages linked below.

Failed transactions are not kept by the index, so the refusals are described, and anyone can repeat them with the buttons on https://kini-live.vercel.app.

## A claim changes in the same transaction as its data

| What | Block | Transaction |
|---|---|---|
| The sandbox number set to 11: claim 8.1 turns NO LONGER TRUE and conclusion 8.2 UNSUPPORTED | 1895373 | `n2/fW27hofW7142yiAJIcqCkNh0DYgmzgMJeDPsnnuk=` |
| Set back to 7: both hold again | 1895381 | `ZrMTR7QPJjw6JkMT0QEcRfCD/ehWzPhJX5TJ2dVovP0=` |

The article: https://onyx.testnets.gno.land/r/nym-kiniapp001/kini/v3:a/8

## Coins paid when a claim became true (`pledge`)

| What | Block | Transaction |
|---|---|---|
| 0.1 GNOT locked on claim 2.1, the coffee price | 1892570 | `dHjRyyGIuUO8Wmi4/t0FFPlw3M9s0lL0L1Fb3KmZhL8=` |
| An early release was refused: "claim 2.1 does not hold: NO LONGER TRUE" | — | failed, not indexed |
| Released once the claim held | 1892573 | `k3HvVmsij0E7Zrg7m87a7GIWXPtetvCmGWrOwCyiMnU=` |
| 0.5 GNOT locked for the grant that pays itself, article 9, still open | 1895354 | `gH8FrFQjNa+fb7lhs/hQKpOYG71nZ65ofJ2SOGRbaac=` |

The pledges: https://onyx.testnets.gno.land/r/nym-kiniapp001/pledge/v3

## Another team's bot refreshed a fact and was paid (`lamp`)

| What | Block | Transaction |
|---|---|---|
| Lamplighter job 18 run by `g1wwry3knapmtxucw9lsq8skq6t6wv28u9mytldk`, which refreshed `wrapped-gnot` | 1892803 | `nsiuIVhaWRqKp8etgii77ef9bKlZdzrEWI42twGQxMY=` |

Nobody on the Kini side sent anything. The bot skips runs that need more than about 24 million gas; the GnoSwap facts measured above that, so the mainnet lamp leaves them out.

## Three people report a number off chain, and the median wins (`panel`)

Panel 2, the stars of gnolang/gno on GitHub, with three members and a quorum of two:

| Member | Reported | Block | Transaction |
|---|---|---|---|
| `g15qvl…lzlx` | 1096 | 1895406 | `HQNDxzBRKKTgLQOIYSpSTCno2lkGoRvTK/3qmwNHyxU=` |
| `g1w7ml…7eel` | 1098 | 1895407 | `qjdIxsl1trMkyUjPpCaL+NkvC+MrNl3jQzlvBvPfHuE=` |
| `g174g0…u974` | 99999, on purpose | 1895409 | `ULtG6OY3VybToOcYk1GypFKhNAeXH1EVZLcWHsx/oow=` |

The fact `panel/v3:p-2` is 1098: one wrong member did not decide it. All three keys belong to the author, so this shows the mechanism, not independence.

## A bonded report became a fact (`witness`)

| What | Block | Transaction |
|---|---|---|
| Statement 1 posted with a bond | 1891283 | `YQSnBE41FhMZezLMBhGAoDtX++8WPc82URph/6vXzIA=` |
| Nobody challenged it; settled and recorded | 1892543 | `gwLYHtFSjCI/kScZJRXKpgDfFZBrjeRXU+MdGa9T1zk=` |

This ran on `witness/v1`. The newer version with drawn juries waits for the testnet's approval.

## A realm refuses to work while its own document is false (`office`)

With the coffee price at 30000, `office.Order` failed with "claim 1.1 does not hold: NO LONGER TRUE". Failed transactions are not indexed; press "Raise the price to 30000", then "Order for the office" on the live reader to see it again.

## What changed after these runs

A security review before mainnet found that a negated conclusion could turn TRUE when a claim deep below it was removed, which could release a pledge. "This conclusion does not hold" is now never proven, the witness author can no longer retract a statement a judge upheld, decisions after the deadline are refused, and calls that take no coins refuse them. These fixes are in the mainnet code and its tests; the testnet `v3` realms predate them.
