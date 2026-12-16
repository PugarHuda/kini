// POST /api/suggest with plain text: the sentences that a fact on chain can check,
// and whether they hold right now. The command line uses it.
import { netOf, readFacts } from '../lib/chain.js'
import { suggest, TRUSTED } from '../lib/suggest.js'

const cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'content-type', 'access-control-allow-methods': 'POST, OPTIONS' }

export async function POST(request) {
  const text = await request.text()
  if (text.length > 50000) return Response.json({ error: 'Send at most 50,000 characters' }, { status: 413, headers: cors })
  try { return Response.json(suggest(text, await readFacts(netOf(new URL(request.url)), TRUSTED)), { headers: cors }) }
  catch { return Response.json({ error: 'The chain did not answer. Try again later.' }, { status: 502, headers: cors }) }
}

export const OPTIONS = () => new Response(null, { status: 204, headers: cors })
