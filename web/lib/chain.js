// Reads Kini through a public node. Used by everything in api/.
const NETS = {
  // index and from: where to read old transactions, and the block before Kini was deployed
  main: { v: 'v0', rpc: 'https://rpc.gno.land', web: 'https://gno.land', index: 'https://indexer.gno.land/graphql/query', from: 2327655 },
  onyx: { v: 'v5', rpc: 'https://rpc.onyx.testnets.gno.land', web: 'https://onyx.testnets.gno.land', index: 'https://indexer.onyx.testnets.gno.land/graphql/query', from: 1900648 },
}
const DEFAULT_NET = 'main' // also in index.html

// The wallet that deployed Kini and wrote most of its articles.
export const TEAM = 'g15qvlxrwtsh86nwj5rwzdyyqlaxnkcewnujlzlx'
// AUTHORS are trusted to speak for Kini in previews, search results and alarms:
// that wallet, and our office realm, which published one article when it was
// deployed and can publish no more (v0 on mainnet, v5 on Onyx).
export const AUTHORS = new Set([TEAM, 'g1m0qg6dnxh9ttqmhlufqlh47qrjt5tgcdx42dm2', 'g1cdzl5gfmr6fxfe3pp0vjfv9dq76q5f22ugljm5'])
// OURS is everybody who does not count as a user. The test wallet is here only:
// its key is handled loosely, so nothing it publishes may pass for Kini's.
export const OURS = new Set([...AUTHORS, 'g1j5vqxwepe29vm3u8rj2ct3a8pxvc23352q67jc'])

export const netNamed = name => NETS[Object.hasOwn(NETS, name ?? '') ? name : DEFAULT_NET]
export const netOf = url => netNamed(url.searchParams.get('net'))

export const realm = (net, name = 'kini') => `/r/nym-kiniapp001/${name}/${net.v}`

// readFacts reads the facts of the named realms of ours. The plain list of facts is
// open to everybody, so strangers could push these off it.
export async function readFacts(net, names, get = read) {
  const lists = await Promise.all(names.map(n => get(net, `json/f?of=gno.land${realm(net, n)}`)))
  return lists.flat()
}

// id returns a positive whole number from the query, or 0.
export function id(url, name) {
  const s = url.searchParams.get(name) ?? ''
  return /^[1-9]\d{0,8}$/.test(s) ? Number(s) : 0
}

// A warm server answers from memory for a few seconds, so a link with junk
// added to beat the CDN cannot turn into dozens of calls to the public node.
// ponytail: per instance only; a shared cache if one instance is not enough.
const recent = new Map(), times = new Map(), FRESH = 15000

export async function read(net, path, name) {
  const key = `${net.rpc} ${realm(net, name)}:${path}`, hit = recent.get(key)
  if (hit && Date.now() - hit.at < FRESH) return structuredClone(await hit.answer)
  if (recent.size > 500) recent.clear()
  const answer = fresh(net, path, name)
  recent.set(key, { at: Date.now(), answer })
  answer.catch(() => recent.delete(key))
  return structuredClone(await answer)
}

async function fresh(net, path, name) {
  const data = '0x' + Buffer.from(`gno.land${realm(net, name)}:${path}`).toString('hex')
  const res = await fetch(`${net.rpc}/abci_query?path=%22vm/qrender%22&data=${data}`, { signal: AbortSignal.timeout(8000) })
  const out = (await res.json()).result?.response?.ResponseBase
  if (!out?.Data) throw new Error('no answer from the chain')
  return JSON.parse(Buffer.from(out.Data, 'base64').toString('utf8'))
}

// readIndex reads the list of articles, which comes in pages of 20. The newest 100
// are enough for every use here.
export async function readIndex(net, get = read) {
  const index = await get(net, 'json')
  for (let page = 2, last = index; last.more && page <= 5; page++) {
    last = await get(net, `json?page=${page}`)
    index.articles.push(...last.articles)
  }
  return index
}

// username is the name that an address registered on gno.land, or null. It never
// throws: a preview without the name is still right. Names hardly ever change, so
// an answer is kept for an hour, and a failure for as long as any other read.
const names = new Map()
export function username(net, addr, ask = lookup) {
  if (!/^g1[a-z0-9]{38}$/.test(addr)) return Promise.resolve(null)
  const key = `${net.rpc} ${addr}`, hit = names.get(key)
  if (hit && Date.now() < hit.until) return hit.name
  if (names.size > 2000) names.clear()
  const entry = { until: Date.now() + 3600000 }
  entry.name = ask(net, addr).catch(() => { entry.until = Date.now() + FRESH; return null })
  names.set(key, entry)
  return entry.name
}

async function lookup(net, addr) {
  const data = '0x' + Buffer.from(`gno.land/r/sys/users.ResolveAddress("${addr}")`).toString('hex')
  const res = await fetch(`${net.rpc}/abci_query?path=%22vm/qeval%22&data=${data}`, { signal: AbortSignal.timeout(5000) })
  const out = (await res.json()).result?.response?.ResponseBase
  if (!out?.Data) throw new Error('no answer from the chain')
  return /\("([^"]+)" string\),\(false bool\)/.exec(Buffer.from(out.Data, 'base64').toString('utf8'))?.[1] ?? null
}

// byline names the author of an article that is not ours: by username when there
// is one, because people read a name and skim an address.
export const byline = (a, short) => a.name ? `@${short && a.name.length > 20 ? `${a.name.slice(0, 20)}…` : a.name}` : short ? `${a.author.slice(0, 12)}…` : a.author

export async function blockTime(net, height) {
  const key = `${net.rpc} ${Number(height)}` // the time of a block never changes
  if (!times.has(key)) {
    const res = await fetch(`${net.rpc}/block?height=${Number(height)}`, { signal: AbortSignal.timeout(8000) })
    if (times.size > 2000) times.clear()
    times.set(key, (await res.json()).result.block.header.time)
  }
  return times.get(key)
}

// plain is the text of an article with every {{fact key}} replaced by its value,
// the way the realm shows it.
export function plain(a) {
  const values = new Map((a.live ?? []).map(f => [f.fact, f.value]))
  return a.body.replace(/\{\{([^{}]+)\}\}/g, (all, key) => values.get(key) ?? '(not reported yet)')
}

// xml escapes s, and replaces what XML 1.0 forbids even when escaped.
export const xml = s => String(s).toWellFormed()
  .replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f￾￿]/g, '�')
  .replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`)
