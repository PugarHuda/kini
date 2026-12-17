// GET /api/badge?a=2 or ?a=2&c=1: a live status badge for a README or a web page.
// ?by=<address> says how long the claims of one author have held.
// ?f=<fact id>&label=<words> shows the value of one fact, such as "19 GNOT in escrow".
import { id, netOf, read, readIndex, xml } from '../lib/chain.js'
import { wordFor } from '../lib/story.js'

const COLOR = { 'TRUE': '#0b6e4f', 'NO LONGER TRUE': '#c8102e', 'UNSUPPORTED': '#c8102e', 'STALE': '#8a5a00', 'NO DATA': '#5a6780' }
const WORST = ['NO LONGER TRUE', 'UNSUPPORTED', 'STALE', 'NO DATA', 'TRUE']

// verdict picks the worst status, and says how many claims share it.
export function verdict(article, claim) {
  const claims = (article?.claims ?? []).filter(c => !claim || c.n === claim)
  if (!claims.length) return ['not found', COLOR['NO DATA']]
  const status = WORST.find(s => claims.some(c => c.status === s)) ?? 'NO DATA'
  const same = claims.filter(c => c.status === status), n = same.length
  const word = same.every(c => wordFor(c) === 'not true') ? 'not true' : status.toLowerCase()
  const all = n === claims.length
  return [(all ? '' : `${n} of ${claims.length} `) + word, COLOR[status]]
}

export function svg(text, color) {
  const left = 38, right = Math.round(text.length * 6.6) + 14, t = xml(text)
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${left + right}" height="20" role="img" aria-label="Kini: ${t}"><title>Kini: ${t}</title>` +
    `<rect width="${left + right}" height="20" rx="3" fill="${color}"/><path d="M3 0h${left - 3}v20H3a3 3 0 0 1-3-3V3a3 3 0 0 1 3-3z" fill="#14213a"/>` +
    `<g fill="#fff" font-family="Verdana,Geneva,DejaVu Sans,sans-serif" font-size="11"><text x="8" y="14">Kini</text><text x="${left + 7}" y="14" textLength="${right - 14}">${t}</text></g></svg>`
}

// valued shows a fact as it is now, with a few words of the reader's choice.
export function valued(fact, label = '') {
  if (!fact?.value) return ['no data', COLOR['NO DATA']]
  return [`${fact.value} ${label.replace(/\s+/g, ' ').trim().slice(0, 40)}`.trim(), COLOR['TRUE']]
}

// lasting says how long somebody's claims have held, for a badge on their page.
export function lasting(articles, height, who) {
  const held = articles.filter(a => a.author === who).flatMap(a => a.claims).filter(c => c.status === 'TRUE' && c.since).map(c => height - c.since)
  if (!held.length) return ['no true claims', COLOR['NO DATA']]
  return [`${held.length} claims true for ${Math.round(held.reduce((a, b) => a + b, 0) / held.length)} blocks on average`, COLOR['TRUE']]
}

async function ofAuthor(net, who) {
  const index = await readIndex(net)
  const theirs = index.articles.filter(a => a.author === who).slice(0, 20)
  return lasting(await Promise.all(theirs.map(a => read(net, `json/${a.id}`))), index.height, who)
}

export async function GET(request) {
  const url = new URL(request.url), by = url.searchParams.get('by') ?? ''
  let out = ['unreachable', COLOR['NO DATA']], age = 10
  try {
    const a = id(url, 'a'), f = id(url, 'f')
    out = /^g1[a-z0-9]{38}$/.test(by) ? await ofAuthor(netOf(url), by)
      : f ? valued(await read(netOf(url), `json/f/${f}`), url.searchParams.get('label') ?? '')
      : verdict(a ? await read(netOf(url), `json/${a}`) : null, id(url, 'c'))
    age = 60
  } catch {} // an image has no better way to say it than its own text
  return new Response(svg(...out), { headers: {
    'content-type': 'image/svg+xml; charset=utf-8',
    'cache-control': `public, max-age=${age}, s-maxage=${age}`,
    'content-security-policy': "default-src 'none'",
  } })
}
