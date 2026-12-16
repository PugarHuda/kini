// node web/lib/check.mjs: everything in api/, without a network.
import assert from 'node:assert/strict'
import { svg, verdict } from '../api/badge.js'
import { card } from '../api/card.js'
import { sharePage } from '../api/share.js'
import { report } from '../api/check.js'
import { reviews } from '../api/claimreview.js'
import { atom, changesOf } from '../api/feed.js'
import { answer } from '../api/mcp.js'
import { id, plain, xml } from './chain.js'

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
assert.equal((await ask('tools/list')).result.tools.length, 4)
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
assert.ok(sharePage(evil, 'https://o', 'https://o/#1').includes('https://o/og/false.png'))
assert.ok(sharePage({ title: 't', claims: [{ n: 1, status: 'TRUE', text: 'a' }] }, 'https://o', 'h').includes('/og/true.png'))
assert.ok(sharePage(null, 'https://o', 'h').includes('/og/none.png'))
console.log('ok')
