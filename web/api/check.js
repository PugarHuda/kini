// GET /api/check?a=2 or ?a=2&c=1: plain text for scripts. 200 means every claim
// is TRUE, 409 that one is not, 404 that there is none, 502 that the chain did
// not answer. The GitHub Action in this repository uses it.
import { id, netOf, read } from '../lib/chain.js'

export function report(article, claim) {
  const claims = (article?.claims ?? []).filter(c => !claim || c.n === claim)
  if (!claims.length) return [404, 'No such claim\n']
  const line = c => `${c.status}: ${c.text}`.replace(/[\u0000-\u001f\u007f]/g, ' ') + (c.now === undefined ? '' : ` (now ${c.now})`.replace(/[\u0000-\u001f\u007f]/g, ' '))
  return [claims.every(c => c.status === 'TRUE') ? 200 : 409, claims.map(line).join('\n') + '\n']
}

export async function GET(request) {
  const url = new URL(request.url), a = id(url, 'a')
  let out = [502, 'The chain did not answer. Try again later.\n']
  try { out = report(a ? await read(netOf(url), `json/${a}`) : null, id(url, 'c')) } catch {}
  return new Response(out[1], { status: out[0], headers: { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff', 'access-control-allow-origin': '*' } })
}
