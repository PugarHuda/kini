// GET /api/health: is Kini working, and will it keep working? 200 means yes, 503
// means that a person should look. Point any uptime monitor at it: the watch job
// on GitHub may start late, and GitHub stops it after 60 days without a commit.
import { netOf, read, readIndex, AUTHORS } from '../lib/chain.js'

const BLOCKS_A_DAY = 22000 // measured on mainnet: 660,000 in about 30 days

// diagnose lists what is wrong, worst first. A stranger can publish a claim that
// is stale by design, so only our own articles count.
export function diagnose(index, lamp, now = Date.now() / 1000) {
  const claims = index.articles.filter(a => AUTHORS.has(a.author)).flatMap(a => a.claims.map(c => ({ ...c, id: `${a.id}.${c.n}` }))), wrong = []
  const stale = claims.filter(c => c.status === 'STALE'), soon = claims.filter(c => c.left > 0)
  if (!index.articles.length) wrong.push('There are no articles')
  if (stale.length) wrong.push(`Too old to trust: claims ${stale.map(c => c.id).join(', ')}`)
  if (soon.length) wrong.push(`Too old within ${Math.ceil(Math.min(...soon.map(c => c.left)) / BLOCKS_A_DAY)} days: claims ${soon.map(c => c.id).join(', ')}`)
  if (!lamp) wrong.push('The refresh job cannot be read')
  else if (!lamp.running) wrong.push('The refresh job is stopped')
  else {
    const days = Math.floor(lamp.balance / lamp.reward) * lamp.every / 86400
    if (days < 3) wrong.push(`The refresh job has coins for ${days.toFixed(1)} more days`)
    if (now - lamp.next > lamp.every) wrong.push(`Nobody has run the refresh job for ${Math.floor((now - lamp.next) / 3600)} hours since it was due`)
  }
  return wrong
}

export async function GET(request) {
  const net = netOf(new URL(request.url)), start = Date.now()
  let status = 503, body
  try {
    const [index, lamp] = await Promise.all([readIndex(net), read(net, 'json', 'lamp').catch(() => null)]), wrong = diagnose(index, lamp)
    if (!wrong.length) status = 200
    body = { ok: !wrong.length, wrong, height: index.height, articles: index.articles.length, nodeAnsweredInMs: Date.now() - start }
  } catch { body = { ok: false, wrong: ['The chain did not answer'] } }
  return Response.json(body, { status, headers: { 'cache-control': 'no-store', 'access-control-allow-origin': '*' } })
}
