// GET /api/claimreview?a=2: the claims of an article as schema.org ClaimReview,
// the format that search engines and fact-checking tools read.
import { blockTime, id, netOf, read, realm, AUTHORS } from '../lib/chain.js'

const RATING = { 'TRUE': [5, 'True'], 'NO LONGER TRUE': [1, 'No longer true'], 'UNSUPPORTED': [2, 'Unsupported'] }

// Claims without a verdict, STALE and NO DATA, are left out: a review has to say
// something. A review is signed "Kini", so it covers only articles of the team:
// anybody can publish, and Kini checks the fact, not the words around it.
export function reviews(a, url, date) {
  if (!AUTHORS.has(a.author)) return []
  return a.claims.filter(c => RATING[c.status]).map(c => ({
    '@context': 'https://schema.org', '@type': 'ClaimReview', url, datePublished: date.slice(0, 10), claimReviewed: c.text,
    author: { '@type': 'Organization', name: 'Kini', url: 'https://kini-live.vercel.app' },
    itemReviewed: { '@type': 'Claim', author: { '@type': 'Person', name: a.author }, appearance: { '@type': 'CreativeWork', url, headline: a.title } },
    reviewRating: { '@type': 'Rating', ratingValue: RATING[c.status][0], worstRating: 1, bestRating: 5, alternateName: RATING[c.status][1] },
  }))
}

export async function GET(request) {
  const url = new URL(request.url), net = netOf(url), a = id(url, 'a')
  try {
    const article = a ? await read(net, `json/${a}`) : null
    if (!article) return Response.json({ error: 'No such article' }, { status: 404 })
    return new Response(JSON.stringify(reviews(article, `${net.web}${realm(net)}:a/${a}`, await blockTime(net, article.height)), null, 2).replace(/</g, '\\u003c'),
      { headers: { 'content-type': 'application/ld+json; charset=utf-8', 'cache-control': 'public, max-age=60, s-maxage=60', 'access-control-allow-origin': '*' } })
  } catch {
    return Response.json({ error: 'The chain did not answer. Try again later.' }, { status: 502 })
  }
}
