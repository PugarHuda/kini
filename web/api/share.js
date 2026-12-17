// GET /s/2 (or /api/share?a=2): the address to post on social media. Crawlers
// read the title, the status and a picture in its colour; people are sent on to
// the article.
import { byline, id, netOf, read, AUTHORS, username, xml } from '../lib/chain.js'
import { wordFor } from '../lib/story.js'
import { verdict } from './badge.js'

export function sharePage(article, origin, href, query = '') {
  const [text] = verdict(article, 0)
  const title = article ? `${article.title} · Kini: ${text}` : 'Kini'
  const about = article ? (AUTHORS.has(article.author) ? '' : `By ${byline(article)}, not by Kini. `) + article.claims.slice(0, 3).map(c => `${wordFor(c).toUpperCase()}: ${c.text}`).join(' · ') : 'Articles that know when they stop being true'
  const t = xml(title), d = xml(about), img = article ? `${origin}/api/og?${query}` : `${origin}/og/none.png`
  const oembed = `${origin}/api/oembed?url=${encodeURIComponent(`${origin}/s/${article?.id}${query.includes('net=') ? `?${query.split('&').find(q => q.startsWith('net='))}` : ''}`)}`
  return `<!doctype html><html lang="en"><meta charset="utf-8"><title>${t}</title>` +
    `<meta property="og:title" content="${t}"><meta property="og:description" content="${d}"><meta name="description" content="${d}">` +
    (article ? `<link rel="alternate" type="application/json+oembed" href="${xml(oembed)}" title="${t}">` : '') +
    `<meta property="og:image" content="${xml(img)}"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630">` +
    `<meta name="twitter:card" content="summary_large_image"><meta property="og:url" content="${xml(href)}">` +
    `<meta http-equiv="refresh" content="0;url=${xml(href)}"><p><a href="${xml(href)}">Read it on Kini</a></p></html>`
}

export async function GET(request) {
  const url = new URL(request.url), a = id(url, 'a'), net = url.searchParams.get('net')
  const href = `${url.origin}/${net === 'main' || net === 'onyx' ? `?net=${net}` : ''}#${a}`
  let article = null
  try { // the visitor is sent on anyway
    article = a ? await read(netOf(url), `json/${a}`) : null
    if (article && !AUTHORS.has(article.author)) article.name = await username(netOf(url), article.author)
  } catch {}
  return new Response(sharePage(article, url.origin, href, `a=${a}${net === 'main' || net === 'onyx' ? `&net=${net}` : ''}`), { headers: {
    'content-type': 'text/html; charset=utf-8',
    'cache-control': 'public, max-age=60, s-maxage=60',
    'content-security-policy': "default-src 'none'; img-src *",
  } })
}
