// Reads Kini through a public node. Used by everything in api/.
const NETS = {
  main: { v: 'v0', rpc: 'https://rpc.gno.land', web: 'https://gno.land' },
  onyx: { v: 'v3', rpc: 'https://rpc.onyx.testnets.gno.land', web: 'https://onyx.testnets.gno.land' },
}
const DEFAULT_NET = 'onyx' // switch to main once the realms are live there, also in index.html

export const netNamed = name => NETS[Object.hasOwn(NETS, name ?? '') ? name : DEFAULT_NET]
export const netOf = url => netNamed(url.searchParams.get('net'))

export const realm = net => `/r/nym-kiniapp001/kini/${net.v}`

// id returns a positive whole number from the query, or 0.
export function id(url, name) {
  const s = url.searchParams.get(name) ?? ''
  return /^[1-9]\d{0,8}$/.test(s) ? Number(s) : 0
}

export async function read(net, path) {
  const data = '0x' + Buffer.from(`gno.land${realm(net)}:${path}`).toString('hex')
  const res = await fetch(`${net.rpc}/abci_query?path=%22vm/qrender%22&data=${data}`, { signal: AbortSignal.timeout(8000) })
  const out = (await res.json()).result?.response?.ResponseBase
  if (!out?.Data) throw new Error('no answer from the chain')
  return JSON.parse(Buffer.from(out.Data, 'base64').toString('utf8'))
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
