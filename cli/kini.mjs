#!/usr/bin/env node
// Checks docs against gno.land from the command line. It reads a public node, and
// needs neither an account nor a server of ours.
//
//   npx github:PugarHuda/kini check README.md       badges whose claim broke
//   npx github:PugarHuda/kini lint docs/*.md        sentences that a fact contradicts
//                                                add --fix to correct the numbers
//   npx github:PugarHuda/kini new my-shop price     a realm that reports a fact
//   npx github:PugarHuda/kini stats                 who uses Kini, from the index
//   npx github:PugarHuda/kini watch --state f.json  what changed since the last run
//   npx github:PugarHuda/kini prove 7 > proof.json  every version of an article, with proofs
//   npx github:PugarHuda/kini verify proof.json     check such a file, without a network
//
// --net main or --net onyx chooses the chain. Exit code 1 means something is wrong.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
import { AUTHORS, netNamed, read, readFacts, OURS, readIndex, realm } from '../web/lib/chain.js'
import { suggest, TRUSTED } from '../web/lib/suggest.js'
import { prove, verify } from './proof.mjs'

const clean = s => String(s).replace(/[\u0000-\u001f\u007f-\u009f]/g, ' ') // text from the chain goes to a terminal

// badges lists the claims behind the Kini badges in a text.
export function badges(text) {
  const found = new Map()
  for (const [all, query] of text.matchAll(/https:\/\/kini-live\.vercel\.app\/api\/badge\?([\w=&;]+)/g)) {
    const q = new URLSearchParams(query.replace(/&amp;/g, '&'))
    if (/^[1-9]\d{0,8}$/.test(q.get('a') ?? '')) found.set(all, { article: Number(q.get('a')), claim: Number(q.get('c')) || 0, net: q.get('net') })
  }
  return [...found.values()]
}

export async function check(files, net, get = read) {
  const out = [], seen = files.flatMap(([name, text]) => badges(text).map(b => ({ ...b, name })))
  for (const b of seen) {
    const a = await get(netNamed(b.net ?? net), `json/${b.article}`), claims = (a?.claims ?? []).filter(c => !b.claim || c.n === b.claim)
    if (!claims.length) out.push({ bad: true, line: `${b.name}: there is no claim ${b.article}${b.claim ? `.${b.claim}` : ''}` })
    for (const c of claims) out.push({ bad: c.status !== 'TRUE', line: `${b.name}: ${c.status}: ${clean(c.text)}${c.now === undefined ? '' : ` (now ${clean(c.now)})`}` })
  }
  return seen.length ? out : [{ bad: true, line: 'No Kini badge found' }]
}

export function lint(files, facts) {
  return files.flatMap(([name, text]) => suggest(text, facts).map(s => ({ bad: s.holds === false, line: s.fact
    ? `${name}: ${s.holds ? 'ok' : 'WRONG?'}: "${clean(s.sentence)}" ${clean(s.fact.slice(s.fact.indexOf(':') + 1))} is ${clean(s.now)}`
    : `${name}: no fact covers: "${clean(s.sentence)}"` })))
}

// score says how many of the sentences that a fact covers fit it.
export function score(files, facts) {
  const covered = files.flatMap(([, text]) => suggest(text, facts)).filter(s => s.fact), fits = covered.filter(s => s.holds).length
  return covered.length ? `Fresh: ${fits} of ${covered.length} sentences that a fact covers fit it (${Math.floor(100 * fits / covered.length)}%)` : 'No fact covers a sentence here'
}

// fix puts the value on chain where a sentence has another number. It only does so
// when nothing is left to guess: the sentence says the fact is exactly a number, it
// stands in the text once, word for word, and the number stands in it once.
export function fix(text, facts) {
  const done = []
  for (const s of suggest(text, facts)) {
    const at = text.indexOf(s.sentence), number = new RegExp(`(?<![\\d.,])${String(s.want).replace('.', '\\.')}(?![\\d%]|[.,]\\d)`, 'g')
    if (s.holds !== false || s.op !== 'is' || !/^\d+(\.\d+)?$/.test(s.now) || at < 0 || text.indexOf(s.sentence, at + 1) >= 0 || s.sentence.match(number)?.length !== 1) continue
    const right = s.sentence.replace(number, s.now)
    text = text.slice(0, at) + right + text.slice(at + s.sentence.length)
    done.push(`"${clean(s.sentence)}" now says ${s.now}`)
  }
  return { text, done }
}

// scaffold is a realm that reports one fact, with its test.
export function scaffold(path, fact) {
  const name = /^gno\.land\/r\/[a-z0-9-]+(?:\/[a-z0-9_]+)*\/(?!v\d+$)([a-z][a-z0-9_]*)(?:\/v\d+)?$/.exec(path)?.[1]
  if (!name) throw new Error('Give the path of your realm, such as gno.land/r/nym-alice123/shop/v0')
  if (!/^[a-z0-9][a-z0-9._-]{0,63}$/.test(fact ?? '')) throw new Error('Give the name of a fact, such as price')
  const kini = `gno.land${realm(netNamed())}`
  return {
    'gnomod.toml': `module = "${path}"\ngno = "0.9"\n`,
    [`${name}.gno`]: `// Package ${name} keeps a number and tells Kini whenever it changes.
package ${name}

import (
	"strconv"

	"${kini}"
)

var (
	owner address
	value int
)

func init(cur realm) { owner = cur.Previous().Address() }

// Set changes the number. Articles about it change in the same transaction.
func Set(cur realm, n int) {
	if cur.Previous().Address() != owner {
		panic("only the owner can do this")
	}
	value = n
	kini.Record(cross(cur), "${fact}", strconv.Itoa(value))
}

// Render shows the number.
func Render(_ string) string { return "# ${name}\\n\\n${fact}: " + strconv.Itoa(value) + "\\n" }
`,
    [`${name}_test.gno`]: `package ${name}

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"${kini}"
)

func TestSetReachesKini(cur realm, t *testing.T) {
	owner = testutils.TestAddress("owner")
	testing.SetRealm(testing.NewUserRealm(owner))
	id := kini.PublishWithClaim(cross(cur), "About ${name}", "A first article.", "It is 7", "${path}:${fact}", "is", "7", 0)
	Set(cross(cur), 7)
	uassert.Equal(t, "TRUE", kini.Status(id, 1))
	Set(cross(cur), 8)
	uassert.Equal(t, "NO LONGER TRUE", kini.Status(id, 1))
}
`,
  }
}

// users counts who called the realms of Kini, and who deployed code that names
// them. The wallets of the team are marked, so nobody mistakes them for users.
export function users(calls, deploys) {
  const by = new Map()
  for (const m of calls.flatMap(tx => tx.messages.map(x => ({ ...x.value, height: tx.block_height })))) {
    if (!m.caller || !m.pkg_path?.startsWith('gno.land/r/nym-kiniapp001/')) continue
    const u = by.get(m.caller) ?? { calls: 0, last: 0 }
    by.set(m.caller, { calls: u.calls + 1, last: Math.max(u.last, m.height) })
  }
  const others = [...by].filter(([who]) => !OURS.has(who)).sort((a, b) => b[1].calls - a[1].calls)
  const builds = [...new Set(deploys.flatMap(tx => tx.messages.map(m => m.value)).filter(v => v?.package && !OURS.has(v.creator)).map(v => v.package.path))]
  const total = others.reduce((n, [, u]) => n + u.calls, 0)
  return [`Outside addresses: ${others.length}, with ${total} direct calls`, `Realms by others that name Kini: ${builds.length}`, ...builds.map(b => `  ${clean(b)}`), ...others.slice(0, 50).map(([who, u]) => `  ${clean(who)}  ${u.calls} calls, last in block ${u.last}`),
    `Calls by the team, which do not count: ${[...OURS].reduce((n, w) => n + (by.get(w)?.calls ?? 0), 0)}`]
}

async function stats(net) {
  const chain = netNamed(net), like = 'nym-kiniapp001'
  const query = `{ c: getTransactions(where: { success: { eq: true }, block_height: { gt: ${chain.from} }, messages: { value: { MsgCall: { pkg_path: { like: "${like}" } } } } }) { block_height messages { value { ... on MsgCall { caller pkg_path } } } }
    d: getTransactions(where: { success: { eq: true }, block_height: { gt: ${chain.from} }, messages: { value: { MsgAddPackage: { package: { files: { body: { like: "${like}" } } } } } } }) { messages { value { ... on MsgAddPackage { creator package { path } } } } } }`
  const { data } = await (await fetch(chain.index, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ query }) })).json()
  if (!data?.c || !data?.d) throw new Error('the transaction index did not answer')
  return users(data.c, data.d)
}

// watch compares the claims with the last run, and looks for signs that the facts
// will stop being refreshed. state is what it returned last time.
export async function watch(state, net, get = read, only = []) {
  const chain = netNamed(net), index = await readIndex(chain, get), now = {}, changed = [], trouble = []
  for (const a of index.articles) {
    if (only.length && !only.includes(a.id)) continue
    for (const c of a.claims) {
      const key = `${a.id}.${c.n}`, old = state?.claims?.[key]
      now[key] = c.status
      if (old && old !== c.status) changed.push(`${clean(a.title)}: "${clean(c.text)}" went from ${old} to ${c.status}${c.now === undefined ? '' : ` (now ${clean(c.now)})`}`)
      if (!only.length && !AUTHORS.has(a.author)) continue // strangers can publish stale claims on purpose
      if (c.status === 'STALE') trouble.push(`Claim ${key} is STALE: ${clean(c.text)}`)
      else if (c.left > 0) trouble.push(`Claim ${key} goes stale in ${c.left} blocks: ${clean(c.text)}`)
    }
  }
  const lamp = await get(chain, 'json', 'lamp').catch(() => null)
  if (lamp) {
    const runs = Math.floor(lamp.balance / lamp.reward), late = Math.floor(Date.now() / 1000) - lamp.next
    if (!lamp.running) trouble.push('The job that refreshes the facts is stopped')
    else if (runs * lamp.every < 2 * 86400) trouble.push(`The refresh job has GNOT for ${runs} more runs, less than two days`)
    else if (late > lamp.every) trouble.push(`Nobody has run the refresh job for ${Math.floor(late / 3600)} hours since it was due`)
  }
  return { claims: now, changed, trouble }
}

// proofs collects every transaction in which Kini announced a change to an article.
async function proofs(article, net) {
  const chain = netNamed(net), pkg = `gno.land${realm(chain)}`
  const of = type => `getTransactions(where: { success: { eq: true }, block_height: { gt: ${chain.from} }, response: { events: { GnoEvent: { type: { eq: "${type}" }, pkg_path: { eq: "${pkg}" } } } } }) { hash block_height response { events { ... on GnoEvent { type pkg_path attrs { key value } } } } }`
  const res = await fetch(chain.index, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ query: `{ p: ${of('ArticlePublished')} e: ${of('ArticleEdited')} }` }) })
  const { data } = await res.json(), out = []
  if (!data?.p || !data?.e) throw new Error('the transaction index did not answer')
  for (const tx of [...data.p, ...data.e].sort((a, b) => a.block_height - b.block_height)) {
    const about = tx.response.events.some(e => e.pkg_path === pkg && /^Article(Published|Edited)$/.test(e.type) && e.attrs.some(a => a.key === 'article' && a.value === String(article)))
    if (!about || out.some(o => o.hash === tx.hash)) continue
    const block = (await (await fetch(`${chain.rpc}/block?height=${Number(tx.block_height)}`)).json()).result
    out.push({ hash: tx.hash, height: tx.block_height, ...prove(block, tx.hash) })
  }
  return out
}

// readable shows the text inside a transaction, which is stored as plain UTF-8.
export const readable = tx => clean((Buffer.from(tx, 'base64').toString('utf8').match(/[^\u0000-\u001f\ufffd]{4,}/g) ?? []).join(' ')).slice(0, 300)

// message is the same news for Slack, which reads text, and Discord, which reads
// content. Claims are written by strangers: neither may turn them into links or
// mentions.
export function message(news) {
  const plain = news.join('\n').slice(0, 1800)
  return { text: plain.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'), mrkdwn: false, unfurl_links: false,
    content: plain.replace(/[\\`*_~|[\]()<>#@:]/g, '\\$&').slice(0, 2000), allowed_mentions: { parse: [] }, flags: 4 }
}

async function main([command, ...rest]) {
  const option = name => { const i = rest.indexOf(`--${name}`); return i < 0 ? undefined : rest.splice(i, 2)[1] }
  const flag = name => { const i = rest.indexOf(`--${name}`); return i >= 0 && !!rest.splice(i, 1) }
  const fixing = flag('fix'), net = option('net'), stateFile = option('state'), hook = process.env.KINI_WEBHOOK
  const say = lines => { for (const l of lines) console.log(l.line); return lines.some(l => l.bad) ? 1 : 0 }
  if (command === 'watch') {
    let state = null
    try { state = JSON.parse(readFileSync(stateFile, 'utf8')) } catch {} // the first run has none
    const now = await watch(state, net, read, rest.map(Number).filter(Boolean))
    for (const l of now.changed) console.log(`CHANGED ${l}`)
    for (const l of now.trouble) console.log(`TROUBLE ${l}`)
    const news = [...now.changed, ...now.trouble.filter(l => !state?.trouble?.includes(l))]
    if (hook && news.length) await fetch(hook, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(message(news)) })
    if (stateFile) writeFileSync(stateFile, JSON.stringify(now))
    return now.trouble.length ? 1 : 0
  }
  if (command === 'prove' && /^[1-9]\d*$/.test(rest[0] ?? '')) {
    const found = await proofs(rest[0], net)
    if (!found.length) throw new Error('no transaction found for that article')
    console.log(JSON.stringify(found, null, 1))
    return 0
  }
  if (command === 'stats') {
    for (const l of await stats(net)) console.log(l)
    return 0
  }
  if (command === 'new') {
    const made = scaffold(rest[0] ?? '', rest[1]), dir = rest[0].split('/').filter(p => !/^v\d+$/.test(p)).at(-1)
    if (existsSync(dir)) throw new Error(`${dir} exists already`)
    mkdirSync(dir)
    for (const [name, text] of Object.entries(made)) writeFileSync(`${dir}/${name}`, text)
    console.log(`Made ${dir}: ${Object.keys(made).join(', ')}\nTest it with: gno test ./${dir}`)
    return 0
  }
  const files = rest.map(f => [f, readFileSync(f, 'utf8')])
  if (command === 'check' && files.length) return say(await check(files, net))
  if (command === 'verify' && files.length) return say(files.flatMap(([name, text]) => JSON.parse(text).map(p => {
    const wrong = verify(p)
    return { bad: !!wrong, line: wrong ? `${name}: block ${clean(p.header?.height)}: ${wrong}` : `${name}: in block ${clean(p.header.height)} of ${clean(p.header.chain_id)} at ${clean(p.header.time)}, hash ${clean(p.blockHash)}\n  ${readable(p.tx)}` }
  })).concat({ line: 'Compare the block hashes with a source you trust, such as another node or an explorer.' }))
  if (command === 'lint' && files.length) {
    const facts = await readFacts(netNamed(net), TRUSTED)
    // anybody can set the price in the demo shop, so it never changes a file
    const steady = facts.filter(f => !f.key.includes('/cafe/'))
    if (fixing) for (const f of files) {
      const out = fix(f[1], steady)
      if (!out.done.length) continue
      writeFileSync(f[0], f[1] = out.text)
      for (const l of out.done) console.log(`${f[0]}: fixed: ${l}`)
    }
    const code = say(lint(files, facts))
    console.log(score(files, facts))
    return code
  }
  console.log('Usage: kini check <files> | kini lint [--fix] <files> | kini new <realm path> <fact> | kini stats | kini watch [--state file] [article numbers] | kini prove <article> | kini verify <files>\n       --net main or onyx chooses the chain')
  return 2
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href || process.argv[1]?.endsWith('kini')) {
  main(process.argv.slice(2)).then(code => { process.exitCode = code }, err => { console.error(`The check could not run: ${err.message}`); process.exitCode = 2 })
}
