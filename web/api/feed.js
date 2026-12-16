// GET /api/feed or ?a=2: an Atom feed of facts that changed, so any feed reader
// can tell you when a claim breaks.
import { blockTime, id, netOf, read, realm, xml } from '../lib/chain.js'

export function atom(self, web, path, title, changes) {
  const entries = changes.map(c => {
    const name = c.fact.slice(c.fact.indexOf(':') + 1), link = `${web}${path}:f/${c.factID}`
    return `<entry><id>${xml(link)}#${c.height}</id><title>${xml(`${name} went from ${c.from} to ${c.to}`)}</title><updated>${xml(c.time)}</updated>` +
      `<link href="${xml(link)}"/><summary>${xml(`${c.note ? c.note + '. ' : ''}Reported by ${c.fact} at block ${c.height}.`)}</summary></entry>`
  })
  const updated = changes.map(c => c.time).sort().at(-1) ?? '2026-12-16T00:00:00Z'
  return `<?xml version="1.0" encoding="utf-8"?><feed xmlns="http://www.w3.org/2005/Atom"><id>${xml(self)}</id><title>${xml(title)}</title>` +
    `<author><name>Kini</name></author><link rel="self" href="${xml(self)}"/><updated>${xml(updated)}</updated>${entries.join('')}</feed>`
}

export async function GET(request) {
  const url = new URL(request.url), net = netOf(url), a = id(url, 'a')
  try {
    let { recent = [] } = await read(net, 'json'), title = 'Kini: facts that changed'
    if (a) {
      const article = await read(net, `json/${a}`)
      if (!article) return new Response('No such article', { status: 404 })
      const used = new Set(article.claims.flatMap(c => [c.fact, c.wantFact]))
      recent = recent.filter(c => used.has(c.fact))
      title = `Kini: ${article.title}`
    }
    const changes = await Promise.all(recent.map(async c => ({ ...c, time: await blockTime(net, c.height) })))
    return new Response(atom(url.href, net.web, realm(net), title, changes), { headers: {
      'content-type': 'application/atom+xml; charset=utf-8', 'cache-control': 'public, max-age=60, s-maxage=60' } })
  } catch {
    return new Response('The chain did not answer. Try again later.', { status: 502 })
  }
}
