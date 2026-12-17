// Reads Kini through a public node. Used by everything in api/.
const NETS = {
  // index and from: where to read old transactions, and the block before Kini was deployed
  main: { v: 'v0', rpc: 'https://rpc.gno.land', web: 'https://gno.land', index: 'https://indexer.gno.land/graphql/query', from: 2327655 },
  onyx: { v: 'v5', rpc: 'https://rpc.onyx.testnets.gno.land', web: 'https://onyx.testnets.gno.land', index: 'https://indexer.onyx.testnets.gno.land/graphql/query', from: 1900648 },
}
const DEFAULT_NET = 'main' // also in index.html

// The wallet that wrote our articles. Anybody can publish, so alarms about the
// health of Kini only look at these, and counts of users leave it out.
export const TEAM = 'g15qvlxrwtsh86nwj5rwzdyyqlaxnkcewnujlzlx'
// Every wallet the team ever used, including test wallets. None of them is a user.
export const OURS = new Set([TEAM, 'g1j5vqxwepe29vm3u8rj2ct3a8pxvc23352q67jc'])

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

export async function read(net, path, name) {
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

export async function blockTime(net, height) {
  const res = await fetch(`${net.rpc}/block?height=${Number(height)}`, { signal: AbortSignal.timeout(8000) })
  return (await res.json()).result.block.header.time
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
