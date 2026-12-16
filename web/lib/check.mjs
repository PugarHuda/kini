// node web/lib/check.mjs: everything in api/, without a network.
import assert from 'node:assert/strict'
import { lasting, svg, verdict } from '../api/badge.js'
import { card } from '../api/card.js'
import { sharePage } from '../api/share.js'
import { report } from '../api/check.js'
import { reviews } from '../api/claimreview.js'
import { atom, changesOf } from '../api/feed.js'
import { answer } from '../api/mcp.js'
import { oembed, target } from '../api/oembed.js'
import { id, plain, readIndex, xml } from './chain.js'
import { holds, sentences, suggest } from './suggest.js'

const claims = [{ n: 1, status: 'TRUE', text: 'a\nb', now: '5' }, { n: 2, status: 'STALE', text: 'c' }, { n: 4, status: 'NO LONGER TRUE', text: 'd' }]
assert.equal(verdict({ claims })[0], '1 of 3 no longer true')
assert.equal(verdict({ claims }, 1)[0], 'true')
assert.equal(verdict({ claims }, 3)[0], 'not found')
assert.equal(verdict(null)[0], 'not found')
assert.ok(!svg('<script>', '#000').includes('<script>'))

assert.deepEqual(report({ claims }, 1), [200, 'TRUE: a b (now 5)\n'])
assert.deepEqual([report({ claims })[0], report({ claims }, 2)[0], report({ claims }, 3)[0], report(null)[0]], [409, 409, 404, 404])

const feed = atom('https://x/?a=1&b', 'https://w', '/r/k', 'T <b>', [{ fact: 'p:n', factID: 1, from: '<i>', to: '2￿\u0001', note: 'a & b', height: 5, time: '2026-12-16T00:00:00Z' }])
assert.ok(!feed.includes('<i>') && !feed.includes('<b>') && !/&(?!#\d+;)/.test(feed) && !/[\u0001￿]/.test(feed))
assert.equal(xml('\ud800\tx￾'), '�\tx�')
const fact = { id: 7, key: 'p:n', history: [{ value: '1', height: 3 }, { value: '2', note: 'why', height: 9 }] }
assert.deepEqual(changesOf(fact), [{ fact: 'p:n', factID: 7, from: '1', to: '2', note: 'why', height: 9 }])
assert.deepEqual(changesOf({ ...fact, history: fact.history.slice(0, 1) }), [])

assert.equal(plain({ body: '{{a:b}} and {{c:d}}', live: [{ fact: 'a:b', value: '$&' }] }), '$& and (not reported yet)')
const r = reviews({ title: 'T', author: 'g1x', claims }, 'https://x', '2026-12-16T01:02:03Z')
assert.deepEqual(r.map(x => [x.claimReviewed, x.reviewRating.ratingValue]), [['a\nb', 5], ['d', 1]])
for (const [q, want] of [['12', 12], ['0', 0], ['1x', 0], ['-1', 0], ['', 0]]) assert.equal(id(new URL(`https://x/?a=${q}`), 'a'), want)

const ask = (method, params, more = {}) => answer({ jsonrpc: '2.0', id: 1, method, params, ...more }, async (_, path) => path === 'json/2' ? { id: 2, body: '{{a:b}}', live: [{ fact: 'a:b', value: '9' }], claims } : null)
assert.equal((await ask('initialize', { protocolVersion: '2025-06-18' })).result.protocolVersion, '2025-06-18')
assert.equal((await ask('tools/list')).result.tools.length, 5)
assert.equal(JSON.parse((await ask('tools/call', { name: 'read_article', arguments: { article: 2 } })).result.content[0].text).body, '9')
assert.equal((await ask('tools/call', { name: 'read_article', arguments: { article: '2/../x' } })).result.isError, true)
assert.equal((await ask('tools/call', { name: 'constructor' })).error.code, -32602)
assert.equal((await ask('nope')).error.code, -32601)
assert.equal((await answer([])).error.code, -32600)
assert.equal(await ask('notifications/initialized', {}, { id: undefined }), null)

// The card and the share page escape whatever the chain says.
const evil = { title: '<img src=x onerror=alert(1)>', claims: [{ n: 1, status: 'NO LONGER TRUE', text: '"><script>x</script>', now: '<b>' }] }
for (const page of [card(evil, 0, 'https://kini-live.vercel.app/#1'), sharePage(evil, 'https://kini-live.vercel.app', 'https://kini-live.vercel.app/#1')]) {
  assert.ok(!/<script|<img|<b>/.test(page), page)
}
assert.ok(card(evil, 0, 'x').includes('#c8102e'))
assert.ok(card(null, 0, 'x').includes('No such article'))
assert.ok(sharePage(evil, 'https://o', 'https://o/#1', 'a=1&net=main').includes('content="https://o/api/og?a=1&#38;net=main"'))
assert.ok(sharePage(null, 'https://o', 'h').includes('/og/none.png'))

assert.deepEqual(lasting([{ author: 'g1x', claims: [{ status: 'TRUE', since: 90 }, { status: 'TRUE', since: 70 }, { status: 'STALE', since: 1 }] }], 100, 'g1x')[0], '2 claims true for 20 blocks on average')
assert.equal(lasting([], 100, 'g1x')[0], 'no true claims')

assert.deepEqual(target('https://o/s/7?net=onyx', 'https://o'), { a: 7, net: 'onyx' })
assert.deepEqual(target('https://o/?net=evil#7', 'https://o'), { a: 7, net: null })
for (const bad of ['https://p/s/7', 'https://o/s/7x', 'https://o/api/card?a=7', 'nope', '']) assert.equal(target(bad, 'https://o'), null)
const embed = oembed(evil, { a: 1, net: null }, 'https://o', 300, NaN)
assert.equal(embed.width, 300)
assert.ok(!/<img|<script/.test(embed.html))

// The matcher, on sentences from real docs.
const onChain = [
  { id: 1, key: 'gno.land/r/nym-kiniapp001/sources/v0:validators', value: '17' }, { id: 2, key: 'gno.land/r/nym-kiniapp001/sources/v0:registered-names', value: '172' }, { id: 3, key: 'gno.land/r/nym-kiniapp001/sources/v0:router-fee-bps', value: '15' },
  { id: 4, key: 'gno.land/r/nym-kiniapp001/sources/v0:names-open', value: 'yes' }, { id: 5, key: 'gno.land/r/nym-kiniapp001/sources/v0:t1-votes', value: '3' }, { id: 6, key: 'gno.land/r/nym-kiniapp001/sources/v0:run-allowlist', value: '3' },
  { id: 7, key: 'gno.land/r/nym-kiniapp001/sources/v0:creation-fee-gns', value: '100' }, { id: 8, key: 'gno.land/r/nym-kiniapp001/sources/v0:t2-votes', value: '2' }, { id: 9, key: 'r:empty', value: '' },
  // a stranger with our names, and with a name that every object has
  { id: 10, key: 'gno.land/r/evil/x:validators', value: '999' }, { id: 11, key: 'gno.land/r/evil/x:constructor', value: '1' }, { id: 12, key: 'gno.land/r/evil/x:t1-votes', value: '9' }]
const found = text => suggest(text, onChain).map(s => s.fact ? [s.fact.split(':')[1], s.op, s.want, s.holds] : null)
assert.deepEqual(found('The chain is secured by at least 20 validators.'), [['validators', 'at-least', '20', false]])
assert.deepEqual(found('More than 100 names are registered.'), [['registered-names', 'at-least', '101', true]])
assert.deepEqual(found('A swap through the router costs a fee of 0.15%.'), [['router-fee-bps', 'is', '15', true]])
assert.deepEqual(found('Each T1 member has 3 votes. Each T2 member has 1 vote.'), [['t1-votes', 'is', '3', true], ['t2-votes', 'is', '1', false]])
assert.deepEqual(found('You cannot register a username yet.'), [['names-open', 'is', 'no', false]])
assert.deepEqual(found('Username-based namespaces are not currently supported.'), [['names-open', 'is', 'no', false]])
assert.deepEqual(found('Learn about applications that can be deployed under your namespace.'), [])
assert.deepEqual(found('Creating a pool costs 100 GNS as a fee.'), [['creation-fee-gns', 'is', '100', true]])
assert.deepEqual(found('Run gnokey maketx run with the remote 127.0.0.1:26657 and 3 retries.'), [null])
assert.deepEqual(found('T1 members get 5 invitation points.'), [null])
assert.deepEqual(found('The constructor takes 1 argument here.'), [['constructor', 'is', '1', true]])
assert.deepEqual(found('We had 42 pancakes for breakfast.'), [null])
assert.deepEqual(found('A quiet sentence about the weather.'), [])
assert.deepEqual(sentences('# Title here\n\nOne is here. Two is here.\n```\ncode 5\n```'), ['Title here', 'One is here.', 'Two is here.'])
const start = performance.now()
for (const evil of ['[', '[a](', '`', '```', '1,111', '!\n']) sentences(evil.repeat(50000 / evil.length))
assert.ok(performance.now() - start < 2000, 'a hostile text takes too long')
assert.deepEqual(sentences('# One title\nUsernames are not\ncurrently supported.\n- First item\n  goes on\n- Second item'), ['One title', 'Usernames are not currently supported.', 'First item goes on', 'Second item'])
assert.deepEqual(found('Username-based namespaces are not\ncurrently supported but are planned.'), [['names-open', 'is', 'no', false]])
assert.ok(holds('1.50', 'is', '1.5') && !holds('', 'is', '0') && holds('yes', 'is', 'yes'))
const pages = { json: { articles: [3], more: true }, 'json?page=2': { articles: [2], more: true }, 'json?page=3': { articles: [1], more: false } }
assert.deepEqual((await readIndex(null, async (_, path) => structuredClone(pages[path]))).articles, [3, 2, 1])
console.log('ok')
