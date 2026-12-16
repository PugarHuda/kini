// GET /api/card?a=2: a small live card to put on any page with an iframe, for
// blogs and docs that cannot show a badge.
import { id, netOf, read, xml } from '../lib/chain.js'
import { verdict } from './badge.js'

const MARK = { 'TRUE': '✓', 'NO LONGER TRUE': '✗', 'UNSUPPORTED': '✗', 'STALE': '◷', 'NO DATA': '?' }

// card is the page for one article, or one claim of it. Everything from the
// chain is escaped.
export function card(article, claim, href) {
  const claims = (article?.claims ?? []).filter(c => !claim || c.n === claim)
  const [text, color] = verdict(article, claim)
  const rows = claims.map(c => `<li><b style="color:${verdict({ claims: [c] })[1]}">${MARK[c.status] ?? '?'}</b> ${xml(c.text)}${c.now === undefined ? '' : ` <i>now ${xml(c.now)}</i>`}</li>`).join('')
  return `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="refresh" content="60">` +
    `<title>Kini: ${xml(article?.title ?? 'not found')}</title><style>` +
    `body{margin:0;font:15px/1.45 system-ui,sans-serif;color:#14213a;background:#fff}a{display:block;padding:12px 14px;color:inherit;text-decoration:none;border:1px solid #d5dce6;border-radius:6px}` +
    `strong{font-size:16px}span{float:right;color:#fff;border-radius:3px;padding:0 6px;font-size:13px}ul{list-style:none;margin:8px 0;padding:0}li{margin:3px 0}i{color:#5a6780}small{color:#5a6780}` +
    `@media(prefers-color-scheme:dark){body{background:#152035;color:#e8edf6}a{border-color:#2a3852}i,small{color:#9aa8c0}}</style>` +
    `<a href="${xml(href)}" target="_blank" rel="noopener"><span style="background:${color}">${xml(text)}</span><strong>${xml(article?.title ?? 'No such article')}</strong>` +
    `<ul>${rows}</ul><small>Checked live against gno.land by Kini</small></a></html>`
}

export async function GET(request) {
  const url = new URL(request.url), a = id(url, 'a'), net = url.searchParams.get('net')
  const href = `${url.origin}/${net === 'main' || net === 'onyx' ? `?net=${net}` : ''}#${a}`
  let body = card(null, 0, href), status = 404
  try {
    const article = a ? await read(netOf(url), `json/${a}`) : null
    body = card(article, id(url, 'c'), href)
    status = article ? 200 : 404
  } catch { status = 502 }
  return new Response(body, { status, headers: {
    'content-type': 'text/html; charset=utf-8',
    'cache-control': 'public, max-age=30, s-maxage=30',
    'content-security-policy': "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors *",
  } })
}
