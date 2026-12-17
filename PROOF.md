# Proof

Every claim in the README that something works on chain, with the transaction that shows it. The first table is mainnet (`gnoland-1`). The others are on the Onyx testnet (`onyx-1`). Unless they say otherwise they ran on `v5`, which is the code of mainnet `v0` except for the paths and for `lamp`.

Failed transactions are not kept by the index, so refusals have no hash here. Anyone can repeat them.

You do not have to trust this file: `npx github:PugarHuda/kini prove 8 > proof.json` collects the transactions of an article, and `kini verify proof.json` rebuilds the hash of each block from them, offline.

## On mainnet

| What | Block | Transaction |
|---|---|---|
| `kini/v0` enabled by the approver of the chain | 2327656 | — |
| The first article published | 2329547 | `ReDopkQ3cExWDcePdetl2iGqFFYlM4XUP/0k5T6yD2E=` |
| 0.5 GNOT locked for the grant that pays itself, article 9 | 2329616 | `rYfhwKvNRryyonDSObWrTdH3TIrGFJm1gXBS8Q5q2yI=` |
| The share of wrapped GNOT in the main GnoSwap pool worked out | 2329636 | `ISzKEJFBEA6AJAWHAlPwoxVNDgqk8WW5tsoVYeKTo4g=` |
| The sandbox number set to 11: claim 8.1 breaks, conclusion 8.2 falls, a paragraph is struck out | 2329645 | `8ZA8iAfYiWmy37SorF+mw1HIN3S38mGLZK48XcseUm4=` |
| Set back to 7 | 2329647 | `Edpr9ijdSP2ovVr+Yipp/jH6dZdDPg+jJ5ElBzJVKak=` |
| Another team's bot, `g1wwry3knapmtxucw9lsq8skq6t6wv28u9mytldk`, ran Lamplighter job 5 and was paid 0.04 GNOT. It refreshed `wrapped-gnot`, 117 blocks after we funded the job | 2329766 | `3BTexLjpnrQQ4OCJtojZ2TPDIT/Fq1QnwDl6nYoFtP4=` |
| The same bot ran it again 12 hours later, and this time the data had moved: `registered-names` went from 181 to 183, and the claims that rest on it were judged by the new number. Nobody on the Kini side sent anything | 2340783 | `BPeYkODvYVBFvKBBwxsMRWyuNg95koCUGPW9LHuBNeI=` |
| The sandbox number set to 11 again, this time from the site's "Ubah" button by a fresh Adena 1.24.1 wallet, `g1j5vqxwepe29vm3u8rj2ct3a8pxvc23352q67jc`, signed in the Adena popup. The same claim and conclusion broke. It is a test wallet we made and funded, so it is not counted as an outside user | 2352267 | `yh43yY09R3XU917oYOWdSOJwIcRzY5jr/1sfvFelwGg=` |
| Set back to 7 from the same button and wallet. Both came back true | 2352306 | `Xk4Rm5oeRXjFZ6izQDv+uHLi/0YFD8q5vFX2Agab7qA=` |
| Alerts through Bellcote, a notifier by another team. Its builder watched only `sandbox/v0:number` with the per-fact watch they added for Kini; we set the number to 11. Each `Set` also changes `sandbox/v0:uses`. Their bot sent one alert a few seconds after the block, and none for `uses` | 2353235 | `0Cd/6eCJdiohafEiKViqvcDdfktTCe48A15njdoH7D8=` |
| Set back to 7: a second alert, again only for `number` | 2353256 | `5nClcc4Ux+fujkrB54qRpNyHN6lxQU+eti+jlbyeUW8=` |

To watch the sandbox number change without a wallet, open [article 8](https://kini-live.vercel.app/#8) and press Play, or read it as it stood in [block 2329645](https://gno.land/r/nym-kiniapp001/kini/v0:a/8?at=2329645).

### What other teams wrote about it

Both are teams of their own, in their own repositories. The links point to the commit we read.

| Team | What they say | Where |
|---|---|---|
| Bellcote | Added watches with a fixed value for Kini, and recorded the same alert test from their side: watch #6, both alerts arrived, the `uses` fact stayed quiet | [their PROOF.md](https://github.com/phoenix-2203/bellcote/blob/fb7a9ecb6f37ba2a771bbb4ed7d7ddd64785d2c7/PROOF.md) |
| Lamplighter | Kini "posts its own jobs from its own realm", job 5 on mainnet. "Nobody on this project wrote or deployed that code." | [their README](https://github.com/sontrh/lamplighter/blob/62635390e4fca1654083748df9e48c704c3aac2b/README.md) |

This shows Kini working with other projects. It does not show outside authors: so far every article on mainnet is by us.

## A claim changes in the same transaction as its data

| What | Block | Transaction |
|---|---|---|
| The sandbox number set to 11: claim 8.1 turns NO LONGER TRUE, conclusion 8.2 UNSUPPORTED, and the paragraph that cites 8.1 is struck out | 1900943 | `cuvnCg4DdXIsGkgk3m26cCDy4jFXSa9nAk/15FvHfI4=` |
| Set back to 7: all of it holds again | 1900945 | `7cxxqTpWhVGkNU35zOQ1X4vRCYLDxp6qz8yWvOIoLUQ=` |

Read it as it stood in [block 1900943](https://onyx.testnets.gno.land/r/nym-kiniapp001/kini/v5:a/8?at=1900943).

## Coins paid when a claim became true (`pledge`)

| What | Block | Transaction |
|---|---|---|
| The coffee price raised to 30000 | 1901041 | `7fcLEMfV8Bom3cU4N4TAG4xUi/UbBrwVDRelYagaJ1Y=` |
| 0.1 GNOT locked on claim 2.1, "A coffee costs 25000" | 1901042 | `UDTkTKm4nQkvOBuL0W3K4wG5YbucF23Ww9JIPgeLQTw=` |
| An early release refused: "claim 2.1 does not hold: NO LONGER TRUE" | — | — |
| The price back at 25000 | 1901044 | `MmToI/6JX57/fPnn3zMXnvk0xoHexxjxVG6mqFCeRZE=` |
| Released | 1901045 | `53/eAx4Bqe81gNQT2u6H57u1u+rz/RypF52EG9UlyD0=` |
| 0.5 GNOT locked for the grant that pays itself, article 9, still open | 1900907 | `YlyqFnL72JjvxlYIeuqERCF6VxlOJTSJoedfK4oiNDc=` |

## A realm refuses to work while its own document is false (`office`)

With the price at 30000, between blocks 1901041 and 1901044, `office.Order` was refused: "claim 1.1 does not hold: NO LONGER TRUE".

## Facts from other teams' realms (`neighbours`)

Sent on 17 December 2026.

| What | Block | Transaction |
|---|---|---|
| The realm deployed | 1915276 | `p6Jia0AOehfbCCeEAzWV9a4CVmQVQlypgj9LYFxY9Qk=` |
| The level of the Rhine at Kaub, 198 cm, read from Almanac | 1915293 | `EepjZfacPBbq4lh9oReHMEhzVhhSRnWqKW69dGTA5Qo=` |
| GNOT that waits in Guildhall quests, 17 | 1915295 | `k/TJyav1itYBkkDkfw9dEXZ2+3kNqgXafD0Fcdb8p7w=` |
| [Article 14](https://kini-live.vercel.app/?net=onyx#14) about the Rhine | 1915313 | `vgSq8ede+gsP3hqKGnLOxPXQJRL1p9Nlnh0cpuEi0v8=` |
| [Article 15](https://kini-live.vercel.app/?net=onyx#15) about Guildhall, Ariadne and Bellcote | 1915316 | `6ZDpgDNMNLSopHPPmGEGm91dUlmf0mrzyVQG4Gn6gSI=` |

## A bonded report, a challenge and a decision (`witness`)

| What | Block | Transaction |
|---|---|---|
| "The latest gno release on GitHub on 16 December 2026" is "v1.9.0", with a bond and one named judge | 1901036 | `T5sLU4a0dvANJs6GDbYzzaL8iUUuyV7Mpn3lc74PGRU=` |
| Somebody else challenged it with the same bond | 1901037 | `56bGm7/isDmRzg9nyLQnEleGnsd9OYDAMsZcir/VfOg=` |
| The challenger tried to decide it: "only a named judge can decide" | — | — |
| The judge upheld it, and it became the fact `witness/v5:s-1` | 1901039 | `wSdKZTNow3PYuuajPdB4Svf5eyQrUzCG5u07YIhRSM0=` |

All three wallets are ours, so this shows the mechanism, not a real dispute.

## A fact from two others (`derive`)

| What | Block | Transaction |
|---|---|---|
| The share of wrapped GNOT in the main GnoSwap pool defined | 1900927 | `0cPYfG6SXh3cO/YLVpUSbqt9vplg6NeU9uVbjrEKJZ0=` |
| Worked out and recorded as `derive/v5:d-1` | 1900929 | `uYZGthTZkoHwG1KJrsengacnV8HyKFFJCPWNKoIbvFo=` |

## Another team's bot refreshed a fact and was paid (`lamp`, on `v3`)

| What | Block | Transaction |
|---|---|---|
| Lamplighter job 18 run by `g1wwry3knapmtxucw9lsq8skq6t6wv28u9mytldk`, which refreshed `wrapped-gnot` | 1892803 | `nsiuIVhaWRqKp8etgii77ef9bKlZdzrEWI42twGQxMY=` |

Nobody on the Kini side sent anything. On the testnet the bot skipped runs that needed more than about 24 million gas. On mainnet it ran one of 24.4 million, with a limit of 30 million. We measured every fact, and only two fit: registered names and wrapped GNOT, at about 20 million. Those change every day, and the lamp refreshes only them since then. `lamp/v6` on the testnet is that version.

## Three people report a number from outside the chain, and the median wins (`panel`, on `v3`)

Panel 2, the stars of gnolang/gno on GitHub, with three members and a quorum of two:

| Member | Reported | Block | Transaction |
|---|---|---|---|
| `g15qvl…lzlx` | 1096 | 1895406 | `HQNDxzBRKKTgLQOIYSpSTCno2lkGoRvTK/3qmwNHyxU=` |
| `g1w7ml…7eel` | 1098 | 1895407 | `qjdIxsl1trMkyUjPpCaL+NkvC+MrNl3jQzlvBvPfHuE=` |
| `g174g0…u974` | 99999, on purpose | 1895409 | `ULtG6OY3VybToOcYk1GypFKhNAeXH1EVZLcWHsx/oow=` |

The fact is 1098: one wrong member did not decide it. All three keys belong to the author, so this shows the mechanism, not independence.

## What two security reviews changed

Both were done with AI before mainnet. They are not an independent audit.

| Found | Now |
|---|---|
| Removing a claim deep below a negated conclusion could make another one TRUE and release a pledge | "This conclusion does not hold" is never proven. See table 2 in [SPEC.md](SPEC.md) |
| Whoever sent the transaction that drew a jury could repeat it until friends of theirs were drawn, because Gno gives a realm no unpredictable number | There is no drawn jury. The author names 1, 3 or 5 judges up front |
| Two people working together could collect the fines of silent jurors | There are no fines |
| A busy fact could make the pages of other people's articles too expensive for a node to answer: 533 billion gas at worst, against a limit of 3 billion | Pages read each history once: 1.6 billion at worst |
| Three backticks in a line could hide a broken paragraph | Only real blocks of code are left alone, and a warning stands next to them |
| An author could take back a statement that a judge had upheld, or a judge could decide too late | Both are refused |
| Coins sent along with a call that takes none were stuck | Such calls refuse them |
| Free wallets could bury a reader note, or push our facts off the list | Notes need a deposit, and facts can be asked for by realm |

`pledge` and `witness` are also tested with hundreds of random calls, and the balance is compared with what the realm owes after each one. We planted a bug in `witness` to see that this test notices.
