// node web/lib/check.mjs: everything in api/, without a network.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { lasting, svg, valued, verdict } from '../api/badge.js'
import { card } from '../api/card.js'
import { sharePage } from '../api/share.js'
import { report } from '../api/check.js'
import { reviews } from '../api/claimreview.js'
import { atom, changesOf } from '../api/feed.js'
import { answer } from '../api/mcp.js'
import { oembed, target } from '../api/oembed.js'
import { diagnose } from '../api/health.js'
import { AUTHORS, byline, id, OURS, plain, readIndex, TEAM, username, xml } from './chain.js'
import { conclude, evaluate, events, margin, minus, whatIf, wordFor } from './story.js'
import { holds, sentences, suggest } from './suggest.js'

const claims = [{ n: 1, status: 'TRUE', text: 'a\nb', now: '5' }, { n: 2, status: 'STALE', text: 'c' }, { n: 4, status: 'NO LONGER TRUE', text: 'd' }]
assert.equal(verdict({ claims })[0], '1 of 3 not true')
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
const r = reviews({ title: 'T', author: TEAM, claims }, 'https://x', '2026-12-16T01:02:03Z')
assert.deepEqual(reviews({ title: 'T', author: 'g1x', claims }, 'https://x', '2026-12-16T01:02:03Z'), []) // strangers get no review signed by Kini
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
// a name is asked for once, also by requests at the same time, and per network
let asked = 0
const askName = async () => { asked++; return 'moul' }, moul = 'g1manfred47kzduec920z88wfr64ylksmdcedlf5'
assert.deepEqual(await Promise.all([username({ rpc: 'a' }, moul, askName), username({ rpc: 'a' }, moul, askName)]), ['moul', 'moul'])
assert.equal(asked, 1)
await username({ rpc: 'b' }, moul, askName)
assert.equal(asked, 2)
assert.equal(await username({ rpc: 'c' }, moul, async () => { throw new Error('down') }), null)
assert.equal(await username({ rpc: 'a' }, 'g1") + evil', askName), null)
assert.equal(asked, 2)
// our office realm publishes too, so its article is ours in previews and in health
const office = 'g1m0qg6dnxh9ttqmhlufqlh47qrjt5tgcdx42dm2'
assert.ok(!sharePage({ ...evil, author: office }, 'https://o', 'h').includes('not by Kini'))
assert.equal(reviews({ title: 'T', author: office, claims }, 'https://x', '2026-12-16T01:02:03Z').length > 0, true)
for (const who of AUTHORS) assert.ok(readFileSync(new URL('../../extension/background.js', import.meta.url), 'utf8').includes(who))
// the test wallet is no user, but it does not speak for Kini either
const tester = [...OURS].filter(w => !AUTHORS.has(w))
assert.equal(tester.length, 1)
assert.ok(sharePage({ ...evil, author: tester[0] }, 'https://o', 'h').includes('not by Kini'))
assert.deepEqual(reviews({ title: 'T', author: tester[0], claims }, 'https://x', '2026-12-16T01:02:03Z'), [])
// a stranger is named by username when there is one, and never as Kini
assert.ok(sharePage({ ...evil, author: 'g1manfred47kzduec920z88wfr64ylksmdcedlf5', name: 'moul' }, 'https://o', 'h').includes('By @moul, not by Kini.'))
assert.equal(byline({ author: 'g1manfred47kzduec920z88wfr64ylksmdcedlf5' }, true), 'g1manfred47k…')
assert.equal(byline({ name: 'x'.repeat(64) }, true), `@${'x'.repeat(20)}…`) // the picture has room for no more
assert.ok(sharePage({ ...evil, author: 'g1manfred47kzduec920z88wfr64ylksmdcedlf5', name: '<b>' }, 'https://o', 'h').includes('By @&#60;b&#62;'))

assert.deepEqual(lasting([{ author: 'g1x', claims: [{ status: 'TRUE', since: 90 }, { status: 'TRUE', since: 70 }, { status: 'STALE', since: 1 }] }], 100, 'g1x')[0], '2 claims true for 20 blocks on average')
assert.equal(lasting([], 100, 'g1x')[0], 'no true claims')
assert.equal(valued({ value: '19' }, '  GNOT  in escrow ')[0], '19 GNOT in escrow')
assert.equal(valued(null)[0], 'no data')
assert.ok(!svg(...valued({ value: '1' }, '<script>')).includes('<script>'))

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
// units: ugnot is compared in GNOT, and a currency is never compared with a bare number
// (the realm reports the validator fee in ugnot, and wrapped GNOT in whole GNOT)
const priced = text => suggest(text, [{ id: 20, key: 'gno.land/r/nym-kiniapp001/govern/v0:validator-fee', value: '20000000' }, { id: 21, key: 'gno.land/r/nym-kiniapp001/cafe/v0:coffee-price', value: '25000' },
  { id: 22, key: 'gno.land/r/nym-kiniapp001/sources/v0:wrapped-gnot', value: '3000' }]).map(s => s.fact ? [s.want, s.holds] : null)
for (const [text, want] of [['Registering a validator costs 20000000 ugnot.', ['20000000', true]], ['Registering a validator costs 20 GNOT.', ['20000000', true]], ['Registering a validator costs 1.5 GNOT.', ['1500000', false]],
  ['The total supply is 3000000000 wugnot.', ['3000', true]], ['The total supply is 3000 wrapped GNOT.', ['3000', true]],
  ['A coffee at Cafe Kini costs 3 GNOT for 250 ml.', null], ['A coffee at Cafe Kini costs $3.', null], ['A coffee costs 3 EUR.', null], ['Kopi seharga Rp 25000.', null], ['A coffee costs 25000.', ['25000', true]]]) assert.deepEqual(priced(text), [want], text)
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

// The rules in story.js say the same as the tables in SPEC.md, which claim_test.gno holds against the realm.
const spec = readFileSync(new URL('../../SPEC.md', import.meta.url), 'utf8').split('## 3.')[1].split('## 4.')[0]
const [head, , ...rows] = spec.split('\n').filter(l => l.startsWith('|')).map(l => l.split('|').slice(1, -1).map(c => c.replace(/\*/g, '').trim()))
assert.equal(rows.length, 5)
for (const [left, ...cells] of rows) cells.forEach((want, i) => assert.equal(conclude([left, head[i + 1]]), want, `${left} and ${head[i + 1]}`))
for (const [value, op, want, out] of [['1.10', 'is', '1.1', 'TRUE'], ['-0', 'is', '0', 'TRUE'], ['yes', 'is-not', 'no', 'TRUE'], ['9', 'at-least', '10', 'NO LONGER TRUE'], ['0.3', 'at-most', '0.30', 'TRUE'], ['99999999999999999999', 'at-least', '99999999999999999998', 'TRUE'],
  ['x', 'at-least', '1', 'NO DATA'], ['98', 'within', '98..102', 'TRUE'], ['103', 'within', '98..102', 'NO LONGER TRUE'], ['1', 'within', '5..2', 'NO DATA'], ['-3', 'within', '-5..-1', 'TRUE']]) assert.equal(evaluate(value, op, want), out, `${value} ${op} ${want}`)
assert.deepEqual([minus('1.5', '0.25'), minus('1', '2.50'), minus('100', '0'), minus('-1', '-1'), minus('1.', '1')], ['1.25', '-1.5', '100', '0', null])

const base = { n: 1, text: 'b', status: 'TRUE', fact: 'r:x', op: 'at-most', want: '10', now: '7' }
const above = (article, n, rest) => ({ id: article, claims: [{ n, text: 'c', status: 'TRUE', restsOn: rest }] }), p1 = { article: 1, n: 1, status: 'TRUE', text: 'b' }
const world = [{ id: 1, claims: [base] }, above(2, 1, [p1]), above(3, 1, [{ article: 2, n: 1, status: 'TRUE' }]), { id: 4, claims: [{ n: 1, status: 'UNSUPPORTED', restsOn: [{ ...p1, not: true }] }] }]
assert.deepEqual(whatIf(world, 'r:x', '11').map(c => [c.id, c.then]), [['1.1', 'NO LONGER TRUE'], ['2.1', 'UNSUPPORTED'], ['3.1', 'UNSUPPORTED'], ['4.1', 'TRUE']])
assert.deepEqual(whatIf(world, 'r:x', '10'), [])
assert.deepEqual(whatIf([{ id: 1, claims: [{ ...base, op: 'at-least', wantFact: 'r:y', want: '5' }] }], 'r:y', '8').map(c => c.then), ['NO LONGER TRUE'])
const far = (status, op, want, now) => { const m = margin({ status, op, want, now }); return m && [m.way, m.by] }
assert.deepEqual([far('TRUE', 'at-most', '10', '7'), far('TRUE', 'at-least', '50', '98.9424'), far('NO LONGER TRUE', 'at-least', '50', '3'), far('NO LONGER TRUE', 'at-most', '5', '7'), far('TRUE', 'within', '10..100', '17'), far('NO LONGER TRUE', 'within', '10..100', '7'), far('NO LONGER TRUE', 'within', '10..100', '101'), far('TRUE', 'is', '5', '5'), far('STALE', 'at-most', '5', '5')],
  [['up', '3'], ['down', '48.9424'], ['up', '47'], ['down', '2'], ['down', '7'], ['up', '3'], ['down', '1'], null, null])
const broken = { status: 'NO LONGER TRUE', added: 5 }
assert.deepEqual([wordFor({ ...broken, flips: [[5, 'NO LONGER TRUE']] }), wordFor({ ...broken, flips: [[5, 'TRUE'], [9, 'NO LONGER TRUE']] }), wordFor({ ...broken, flips: [[8, 'NO LONGER TRUE']] }), wordFor(broken), wordFor(base)], ['not true', 'no longer true', 'no longer true', 'not true', 'true'])
const story = { id: 1, title: 'T', claims: [{ ...base, flips: [[5, 'TRUE'], [9, 'NO LONGER TRUE']] }, { n: 2, text: 'd', until: '2026-01-01T00:00:00Z', status: 'NO LONGER TRUE' }, { n: 3, text: 's', status: 'STALE', reported: 10, maxAge: 20, flips: [[5, 'TRUE']] }] }
assert.deepEqual(events(story).map(e => [e.n, e.height ?? e.time, e.from, e.to]), [[3, 31, 'TRUE', 'STALE'], [1, 9, 'TRUE', 'NO LONGER TRUE'], [2, '2026-01-01T00:00:00Z', 'TRUE', 'NO LONGER TRUE']])
assert.match(atom('s', 'w', '/r', 't', events(story).map(e => ({ time: '2026-01-02T00:00:00Z', ...e }))), /NO LONGER TRUE: b.*<\/title>/)
assert.equal(verdict({ claims: [{ ...broken, n: 1, flips: [[5, 'NO LONGER TRUE']] }] })[0], 'not true')

const lamp = { running: true, balance: 400000, reward: 40000, every: 43200, next: 1000 }, sound = { articles: [{ id: 1, author: TEAM, claims: [base] }] }
assert.deepEqual(diagnose(sound, lamp, 1000), [])
assert.equal(diagnose(sound, { ...lamp, balance: 40000 }, 1000 + 2 * 43200).length, 2)
assert.deepEqual(diagnose({ articles: [...sound.articles, { id: 2, author: 'g1x', claims: [{ ...base, status: 'STALE' }] }] }, lamp, 1000), [])
assert.equal(diagnose({ articles: [{ id: 1, author: TEAM, claims: [{ ...base, status: 'STALE' }, { ...base, left: 5 }] }] }, null).length, 3)
console.log('ok')
