# Contributing

The most useful things, easiest first:

1. **Write an article** about something on gno.land that people get wrong. [Start here](https://kini-live.vercel.app/#new).
2. **Report a fact from your realm.** `npx github:PugarHuda/kini new gno.land/r/<your name>/shop/v0 price` writes one that works. It is one line in a realm you have.
3. **Teach the matcher a fact.** `web/lib/suggest.js` finds sentences that a fact can check. Add a pattern to `ABOUT`, a sentence from a real page to `web/lib/check.mjs`, and copy the file to `extension/`.
4. **Translate the site.** Copy `web/lib/id.js`. A missing line stays English.

Before you send a change:

```sh
node web/lib/check.mjs && node cli/check.mjs
GNOROOT=/path/to/gno scripts/test.sh   # if you touched a realm
node scripts/e2e.mjs                   # if you touched the site; needs playwright
```

Two rules decide most questions. Kini never calls code of other people, so sources push and the core does not pull. And it never shows something old as if it were live: when the chain does not answer, the page says so.

Found a way to forge a fact or take coins? Please keep the details out of public issues. Open one that only asks for a private contact.
