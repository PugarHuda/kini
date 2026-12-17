// GET /api/feed or ?a=2: an Atom feed of claims and facts that changed, so any
// feed reader can tell you when a claim breaks, goes stale or runs out.
import { blockTime, id, netOf, read, readIndex, realm, xml } from '../lib/chain.js'
import { events } from '../lib/story.js'

const MAX = 30
const EACH = 6 // from one article in the feed of everything, so that none can crowd out the rest

const newest = changes => [...changes].sort((x, y) => (y.height ?? Infinity) - (x.height ?? Infinity))

// clean drops line breaks and other control characters, which a title cannot hold.
const clean = s => String(s).replace(/[\u0000-\u001f\u007f]/g, ' ')

export function atom(self, web, path, title, changes) {
  const entries = changes.map(c => {
    if (c.to && c.text !== undefined) {
      const link = `${web}${path}:a/${c.article}`
      return `<entry><id>${xml(link)}#c-${c.n}-${xml(c.height ?? c.time)}</id><title>${xml(clean(`${c.to}: ${c.text}`))}</title><updated>${xml(c.time)}</updated>` +
        `<link href="${xml(link)}"/><summary>${xml(`Claim ${c.article}.${c.n} of “${c.title}” went from ${c.from} to ${c.to}${c.height ? ` at block ${c.height}` : ''}.`)}</summary></entry>`
    }
    const name = c.fact.slice(c.fact.indexOf(':') + 1), link = `${web}${path}:f/${c.factID}`
    return `<entry><id>${xml(link)}#${c.height}</id><title>${xml(`${name} went from ${c.from} to ${c.to}`)}</title><updated>${xml(c.time)}</updated>` +
      `<link href="${xml(link)}"/><summary>${xml(`${c.note ? c.note + '. ' : ''}Reported by ${c.fact} at block ${c.height}.`)}</summary></entry>`
  })
  const updated = changes.map(c => c.time).sort().at(-1) ?? '2026-12-16T00:00:00Z'
  return `<?xml version="1.0" encoding="utf-8"?><feed xmlns="http://www.w3.org/2005/Atom"><id>${xml(self)}</id><title>${xml(title)}</title>` +
    `<author><name>Kini</name></author><link rel="self" href="${xml(self)}"/><updated>${xml(updated)}</updated>${entries.join('')}</feed>`
}

// changesOf turns the history of one fact into steps. The first report is not a
// change.
export const changesOf = f => f.history.slice(1).map((c, i) =>
  ({ fact: f.key, factID: f.id, from: f.history[i].value, to: c.value, note: c.note, height: c.height }))

// An article's feed is built from the facts it uses, not from the list of recent
// changes on the front page: other realms could push its changes off that list.
async function ofArticle(net, article) {
  const ids = new Set([...article.claims, ...(article.live ?? [])].map(c => c.factID).filter(Boolean))
  const facts = await Promise.all([...ids].slice(0, 25).map(n => read(net, `json/f/${n}`)))
  return facts.filter(Boolean).flatMap(changesOf).sort((a, b) => b.height - a.height).slice(0, MAX)
}

export async function GET(request) {
  const url = new URL(request.url), net = netOf(url), a = id(url, 'a')
  try {
    let recent, title = 'Kini: what changed'
    if (a) {
      const article = await read(net, `json/${a}`)
      if (!article) return new Response('No such article', { status: 404 })
      recent = [...events(article), ...await ofArticle(net, article)]
      title = `Kini: ${article.title}`
    } else {
      const index = await readIndex(net)
      // ponytail: the claims of the 30 newest articles; ask for ?a= to follow an older one
      const articles = await Promise.all(index.articles.slice(0, 30).map(x => read(net, `json/${x.id}`)))
      recent = [...articles.flatMap(x => newest(events(x)).slice(0, EACH)), ...index.recent ?? []]
    }
    // a deadline has a time and no block, so put everything in the order of time
    recent = [...newest(recent.filter(c => c.height)).slice(0, MAX), ...recent.filter(c => !c.height)]
    const times = new Map(await Promise.all([...new Set(recent.map(c => c.height).filter(Boolean))].map(async h => [h, await blockTime(net, h)])))
    const timed = recent.map(c => ({ ...c, time: c.time ?? times.get(c.height) })).sort((x, y) => Date.parse(y.time) - Date.parse(x.time)).slice(0, MAX)
    return new Response(atom(url.href, net.web, realm(net), title, timed), { headers: {
      'content-type': 'application/atom+xml; charset=utf-8', 'cache-control': 'public, max-age=60, s-maxage=60' } })
  } catch {
    return new Response('The chain did not answer. Try again later.', { status: 502 })
  }
}
