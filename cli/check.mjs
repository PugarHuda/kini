// node cli/check.mjs: the command line tool, without a network.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { prove, root, verify } from './proof.mjs'
import { badges, check, lint, message, watch } from './kini.mjs'

const md = 'x https://kini-live.vercel.app/api/badge?a=7 y https://kini-live.vercel.app/api/badge?a=6&amp;c=2&amp;net=main https://kini-live.vercel.app/api/badge?a=x'
assert.deepEqual(badges(md), [{ article: 7, claim: 0, net: null }, { article: 6, claim: 2, net: 'main' }])

const claims = [{ n: 1, status: 'TRUE', text: 'one', now: '1' }, { n: 2, status: 'NO LONGER TRUE', text: 'two\u001b[31m', now: '3' }]
const get = async (_, path) => path === 'json/7' ? { claims } : null
const out = await check([['a.md', md]], undefined, get)
assert.deepEqual(out.map(l => l.bad), [false, true, true])
assert.ok(!out.some(l => l.line.includes('\u001b')))
assert.equal((await check([['a.md', 'none']], undefined, get))[0].bad, true)

const facts = [{ id: 1, key: 'gno.land/r/nym-kiniapp001/sources/v0:validators', value: '17' }]
assert.deepEqual(lint([['a.md', 'There are 20 validators. There are 17 validators. I ate 3 cakes today.']], facts).map(l => l.bad), [true, false, false])

const chain = (status, left, balance, running = true) => async (_, path, realm) => realm === 'lamp'
  ? { balance, reward: 40000, every: 10800, next: Math.floor(Date.now() / 1000) + 60, running }
  : { articles: [{ id: 1, title: 'T', claims: [{ n: 1, status, text: 'c', now: '9', left }] }] }
const first = await watch(null, undefined, chain('TRUE', 0, 1e6))
assert.deepEqual([first.changed, first.trouble], [[], []])
const second = await watch(first, undefined, chain('NO LONGER TRUE', 0, 1e6))
assert.deepEqual(second.changed, ['T: "c" went from TRUE to NO LONGER TRUE (now 9)'])
assert.equal((await watch(second, undefined, chain('TRUE', 50, 40000))).trouble.length, 2)
assert.match((await watch(null, undefined, chain('TRUE', 0, 1e6, false))).trouble[0], /stopped/)
assert.deepEqual((await watch(first, undefined, chain('NO LONGER TRUE', 0, 1e6), [2])).changed, [])

const post = message(['<https://evil|click> [click](https://evil) @everyone'])
assert.ok(!post.text.includes('<') && !/(^|[^\\])[[@]/.test(post.content))

// A real transaction of the testnet, and what happens when somebody changes it.
const [sample] = JSON.parse(readFileSync(new URL('proof-sample.json', import.meta.url)))
assert.equal(verify(sample), null)
const bent = Buffer.from(sample.tx, 'base64')
bent[100] ^= 1
assert.match(verify({ ...sample, tx: bent.toString('base64') }), /does not belong to this header/)
assert.match(verify({ ...sample, header: { ...sample.header, time: '2020-01-01T00:00:00Z' } }), /block hash/)
// paths in blocks of any size lead to the root
for (let n = 1; n < 12; n++) for (let i = 0; i < n; i++) {
  const txs = Array.from({ length: n }, (_, k) => Buffer.from(`tx ${k}`)), sum = t => createHash('sha256').update(t).digest()
  const p = prove({ block: { header: { data_hash: root(txs.map(sum)).toString('base64') }, data: { txs: txs.map(t => t.toString('base64')) } }, block_meta: { block_id: { hash: '' } } }, sum(txs[i]).toString('base64'))
  assert.ok(!/this header/.test(verify({ ...p, header: { ...sample.header, data_hash: p.header.data_hash } })), `${i} of ${n}`)
}

// the browser extension carries a copy, because it cannot import from outside
const file = p => readFileSync(new URL(p, import.meta.url), 'utf8')
assert.equal(file('../extension/suggest.js'), file('../web/lib/suggest.js'), 'copy web/lib/suggest.js to extension/')
console.log('ok')
