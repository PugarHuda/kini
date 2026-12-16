// GET /api/oembed?url=https://kini-live.vercel.app/s/7: lets Notion, Ghost,
// WordPress and others turn a pasted link into a live card by themselves.
// See https://oembed.com
import { netNamed, read, xml } from '../lib/chain.js'

// target finds the article in one of our own links: /s/7 or /#7, with ?net=.
export function target(link, origin) {
  let u
  try { u = new URL(link) } catch { return null }
  const m = /^\/s\/([1-9]\d{0,8})\/?$/.exec(u.pathname) ?? (u.pathname === '/' ? /^#([1-9]\d{0,8})$/.exec(u.hash) : null)
  const net = u.searchParams.get('net')
  return u.origin === origin && m ? { a: Number(m[1]), net: net === 'main' || net === 'onyx' ? net : null } : null
}

export function oembed(article, t, origin, maxwidth, maxheight) {
  const size = (n, usual, least) => Number.isInteger(n) && n > 0 ? Math.max(least, Math.min(usual, n)) : usual
  const width = size(maxwidth, 640, 240), height = size(maxheight, 90 + 28 * Math.min(8, article.claims.length), 90)
  const src = `${origin}/api/card?${new URLSearchParams({ a: t.a, ...(t.net && { net: t.net }) })}`
  return { version: '1.0', type: 'rich', provider_name: 'Kini', provider_url: origin, title: article.title, cache_age: 300, width, height,
    html: `<iframe src="${xml(src)}" width="${width}" height="${height}" style="border:0" title="${xml(article.title)}"></iframe>` }
}

export async function GET(request) {
  const url = new URL(request.url), t = target(url.searchParams.get('url') ?? '', url.origin)
  if (!t) return Response.json({ error: 'Not a link to a Kini article' }, { status: 404 })
  if ((url.searchParams.get('format') ?? 'json') !== 'json') return new Response('Only JSON', { status: 501 })
  try {
    const article = await read(netNamed(t.net), `json/${t.a}`)
    if (!article) return Response.json({ error: 'No such article' }, { status: 404 })
    return Response.json(oembed(article, t, url.origin, Number(url.searchParams.get('maxwidth')), Number(url.searchParams.get('maxheight'))),
      { headers: { 'access-control-allow-origin': '*', 'cache-control': 'public, max-age=300, s-maxage=300' } })
  } catch { return Response.json({ error: 'The chain did not answer. Try again later.' }, { status: 502 }) }
}
