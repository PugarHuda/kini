#!/usr/bin/env node
// Checks docs against gno.land from the command line. It reads a public node, and
// needs neither an account nor a server of ours.
//
//   npx github:PugarHuda/kini check README.md       badges whose claim broke
//   npx github:PugarHuda/kini lint docs/*.md        sentences that a fact contradicts
//   npx github:PugarHuda/kini watch --state f.json  what changed since the last run
//   npx github:PugarHuda/kini prove 7 > proof.json  every version of an article, with proofs
//   npx github:PugarHuda/kini verify proof.json     check such a file, without a network
//
// --net main or --net onyx chooses the chain. Exit code 1 means something is wrong.
import { readFileSync, writeFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
import { netNamed, read, readFacts, readIndex, realm } from '../web/lib/chain.js'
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
  const net = option('net'), stateFile = option('state'), hook = process.env.KINI_WEBHOOK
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
  const files = rest.map(f => [f, readFileSync(f, 'utf8')])
  if (command === 'check' && files.length) return say(await check(files, net))
  if (command === 'verify' && files.length) return say(files.flatMap(([name, text]) => JSON.parse(text).map(p => {
    const wrong = verify(p)
    return { bad: !!wrong, line: wrong ? `${name}: block ${clean(p.header?.height)}: ${wrong}` : `${name}: in block ${clean(p.header.height)} of ${clean(p.header.chain_id)} at ${clean(p.header.time)}, hash ${clean(p.blockHash)}\n  ${readable(p.tx)}` }
  })).concat({ line: 'Compare the block hashes with a source you trust, such as another node or an explorer.' }))
  if (command === 'lint' && files.length) return say(lint(files, await readFacts(netNamed(net), TRUSTED)))
  console.log('Usage: kini check <files> | kini lint <files> | kini watch [--state file] [article numbers] | kini prove <article> | kini verify <files>\n       --net main or onyx chooses the chain')
  return 2
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href || process.argv[1]?.endsWith('kini')) {
  main(process.argv.slice(2)).then(code => { process.exitCode = code }, err => { console.error(`The check could not run: ${err.message}`); process.exitCode = 2 })
}
