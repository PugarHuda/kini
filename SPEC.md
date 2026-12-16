# What each status means

The rules live in [`claim/claim.gno`](claim/claim.gno). `TestSpecTables` in [`claim/claim_test.gno`](claim/claim_test.gno) checks every cell of tables 2 and 3, and `TestPropertiesHoldForManyNumbers` checks table 1 on 2000 generated numbers.

## 1. A claim about a fact

The first row that fits decides.

| Situation | Status |
|---|---|
| The fact, or the fact it is compared with, was never reported | NO DATA |
| The older report is more than `maxAge` blocks old, and `maxAge` is not 0 | STALE |
| `at-least`, `at-most` or `within`, and one side is not a plain decimal number | NO DATA |
| The comparison holds | TRUE |
| It does not | NO LONGER TRUE |

Numbers are compared digit by digit, never as floats, so `1.10` is `1.1` and `0.1 + 0.2` problems cannot occur. `is` and `is-not` also work on text.

A **deadline** is TRUE before its time and NO LONGER TRUE from then on.

## 2. `!`, "this claim must not hold"

| The claim | With `!` |
|---|---|
| TRUE | NO LONGER TRUE |
| NO LONGER TRUE | TRUE |
| STALE | STALE |
| NO DATA | NO DATA |
| UNSUPPORTED | UNSUPPORTED |

The last row matters for money. A conclusion that lost its support may still be right, so its opposite is not proven. Otherwise, removing one claim deep in a chain could make another one TRUE and release a pledge.

## 3. A conclusion that rests on two claims

| | TRUE | NO LONGER TRUE | STALE | NO DATA | UNSUPPORTED |
|---|---|---|---|---|---|
| **TRUE** | TRUE | UNSUPPORTED | STALE | NO DATA | UNSUPPORTED |
| **NO LONGER TRUE** | UNSUPPORTED | UNSUPPORTED | UNSUPPORTED | UNSUPPORTED | UNSUPPORTED |
| **STALE** | STALE | UNSUPPORTED | STALE | NO DATA | UNSUPPORTED |
| **NO DATA** | NO DATA | UNSUPPORTED | NO DATA | NO DATA | UNSUPPORTED |
| **UNSUPPORTED** | UNSUPPORTED | UNSUPPORTED | UNSUPPORTED | UNSUPPORTED | UNSUPPORTED |

More claims work the same way, and their order does not matter. A conclusion is never NO LONGER TRUE. A claim that its author removed counts as UNSUPPORTED, with or without `!`.

## 4. What always holds

- The status is worked out on every read. Nothing stores it, so nothing can forget to update it.
- A conclusion can only name claims that exist, and claims never change, so there are no circles.
- `StatusAt(article, claim, block)` uses the values of that block and ignores maximum ages, because the blocks of unchanged reports are not kept.
- `pledge` and `witness` hold exactly the coins they owe after every call. Their tests check this after each of hundreds of random calls.
