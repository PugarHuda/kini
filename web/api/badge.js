// GET /api/badge?a=2 or ?a=2&c=1: a live status badge for a README or a web page.
import { id, netOf, read, xml } from '../lib/chain.js'

const COLOR = { 'TRUE': '#0b6e4f', 'NO LONGER TRUE': '#c8102e', 'UNSUPPORTED': '#c8102e', 'STALE': '#8a5a00', 'NO DATA': '#5a6780' }
const WORST = ['NO LONGER TRUE', 'UNSUPPORTED', 'STALE', 'NO DATA', 'TRUE']

// verdict picks the worst status, and says how many claims share it.
export function verdict(article, claim) {
  const claims = (article?.claims ?? []).filter(c => !claim || c.n === claim)
  if (!claims.length) return ['not found', COLOR['NO DATA']]
  const status = WORST.find(s => claims.some(c => c.status === s)) ?? 'NO DATA'
  const n = claims.filter(c => c.status === status).length
  const all = n === claims.length
  return [(all ? '' : `${n} of ${claims.length} `) + status.toLowerCase(), COLOR[status]]
}

export function svg(text, color) {
  const left = 38, right = Math.round(text.length * 6.6) + 14, t = xml(text)
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${left + right}" height="20" role="img" aria-label="Kini: ${t}"><title>Kini: ${t}</title>` +
    `<rect width="${left + right}" height="20" rx="3" fill="${color}"/><path d="M3 0h${left - 3}v20H3a3 3 0 0 1-3-3V3a3 3 0 0 1 3-3z" fill="#14213a"/>` +
    `<g fill="#fff" font-family="Verdana,Geneva,DejaVu Sans,sans-serif" font-size="11"><text x="8" y="14">Kini</text><text x="${left + 7}" y="14" textLength="${right - 14}">${t}</text></g></svg>`
}

export async function GET(request) {
  const url = new URL(request.url)
  let out = ['unreachable', COLOR['NO DATA']], age = 10
  try {
    const a = id(url, 'a')
    out = verdict(a ? await read(netOf(url), `json/${a}`) : null, id(url, 'c'))
    age = 60
  } catch {} // an image has no better way to say it than its own text
  return new Response(svg(...out), { headers: {
    'content-type': 'image/svg+xml; charset=utf-8',
    'cache-control': `public, max-age=${age}, s-maxage=${age}`,
    'content-security-policy': "default-src 'none'",
  } })
}
