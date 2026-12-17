// GET /api/og?a=7: the preview picture of a shared link, with the title and the
// status. If anything goes wrong it falls back to a plain picture in og/.
import { ImageResponse } from '@vercel/og'
import { byline, id, netOf, read, AUTHORS, username } from '../lib/chain.js'
import { wordFor } from '../lib/story.js'
import { verdict } from './badge.js'

const BRIGHT = { '#0b6e4f': '#4fd1a1', '#c8102e': '#ff6b7f', '#8a5a00': '#e3b25a', '#5a6780': '#9aa8c0' }
// the mark of icon.svg without its background
const LOGO = 'data:image/svg+xml;base64,' + Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" viewBox="10 8 46 48"><path d="M13 12h10v40H13z" fill="#fff"/><path d="M26 32.5 39.7 12H52L38.3 32.5z" fill="#4fd1a1"/><path d="M27.7 35.5H40l3.900 5.7H31.600z" fill="#ff6b7f"/><path d="M36.5 45.200h12.200L53.3 52H41z" fill="#ff6b7f"/></svg>').toString('base64')
const box = (style, ...children) => ({ type: 'div', props: { style: { display: 'flex', ...style }, children } })

// picture is the layout, as the plain objects that @vercel/og draws. Text stays
// text, so nothing from the chain can become markup.
export function picture(article) {
  const [text, color] = verdict(article, 0), tint = BRIGHT[color] ?? '#9aa8c0'
  const claims = article.claims.slice(0, 3).map(c => box({ fontSize: 30, color: '#c9d2e3', marginTop: 12 }, `${wordFor(c).toUpperCase()}: ${c.text}`.slice(0, 74)))
  return box({ width: 1200, height: 630, background: '#14213a', color: '#fff' },
    box({ width: 24, height: 630, background: tint }),
    box({ width: 1032, height: 510, margin: '60px 72px', flexDirection: 'column', justifyContent: 'space-between' },
      box({ justifyContent: 'space-between', fontSize: 40 }, box({ alignItems: 'center', fontWeight: 700 }, { type: 'img', props: { src: LOGO, width: 50, height: 52, style: { marginRight: 20 } } }, 'Kini',
        // in the header, where no text from the chain can push it out of the picture
        AUTHORS.has(article.author) ? null : box({ fontSize: 22, fontWeight: 400, color: '#9aa8c0', marginLeft: 20 }, `by ${byline(article, true)}, not by Kini`)), box({ color: tint }, text)),
      box({ fontSize: article.title.length > 60 ? 58 : 72, lineHeight: 1.15, maxHeight: 205, overflow: 'hidden' }, article.title),
      box({ flexDirection: 'column' }, ...claims)))
}

export async function GET(request) {
  const url = new URL(request.url), a = id(url, 'a')
  try {
    const net = netOf(url), article = a ? await read(net, `json/${a}`) : null
    if (article && !AUTHORS.has(article.author)) article.name = await username(net, article.author)
    const drawn = new ImageResponse(picture(article), { width: 1200, height: 630 })
    return new Response(await drawn.arrayBuffer(), { headers: { 'content-type': 'image/png', 'cache-control': 'public, max-age=300, s-maxage=300' } })
  } catch { return Response.redirect(`${url.origin}/og/none.png`, 302) }
}
