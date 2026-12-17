// Reads Kini through a public node. The page itself is never sent anywhere: the
// facts come in, and the matching happens in the tab.
const NETS = {
  main: { v: 'v0', rpc: 'https://rpc.gno.land', site: 'https://kini-live.vercel.app/?net=main' },
  onyx: { v: 'v5', rpc: 'https://rpc.onyx.testnets.gno.land', site: 'https://kini-live.vercel.app/?net=onyx' },
}

const TRUSTED = ['sources', 'govern', 'pools', 'cafe'] // our own realms: anybody can report facts with their names
// Anybody can publish, so the panel lists only our articles. The same list as OURS in web/lib/chain.js.
const OURS = new Set(['g15qvlxrwtsh86nwj5rwzdyyqlaxnkcewnujlzlx', 'g1j5vqxwepe29vm3u8rj2ct3a8pxvc23352q67jc', 'g1m0qg6dnxh9ttqmhlufqlh47qrjt5tgcdx42dm2', 'g1cdzl5gfmr6fxfe3pp0vjfv9dq76q5f22ugljm5'])

// names says whether a body links to this page itself, not to a page below it.
const names = (body, page) => new RegExp(page.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '(?![\\w/.-])').test(body)

async function read(net, path) {
  const data = '0x' + [...new TextEncoder().encode(`gno.land/r/nym-kiniapp001/kini/${net.v}:${path}`)].map(b => b.toString(16).padStart(2, '0')).join('')
  const out = (await (await fetch(`${net.rpc}/abci_query?path=%22vm/qrender%22&data=${data}`)).json()).result?.response?.ResponseBase
  if (!out?.Data) throw new Error('Kini is not on this chain yet')
  return JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(out.Data), c => c.charCodeAt(0))))
}

async function load(page) {
  const name = (await chrome.storage.sync.get({ net: 'main' })).net, net = NETS[name] ?? NETS.main
  const [facts, index] = await Promise.all([Promise.all(TRUSTED.map(n => read(net, `json/f?of=gno.land/r/nym-kiniapp001/${n}/${net.v}`))).then(lists => lists.flat()), read(net, 'json')])
  const full = await Promise.all(index.articles.slice(0, 30).map(a => read(net, `json/${a.id}`)))
  return { facts, site: net.site, articles: full.filter(a => OURS.has(a.author) && names(a.body, page)).map(a => ({ id: a.id, title: a.title, claims: a.claims.map(c => ({ text: c.text, status: c.status })) })) }
}

chrome.runtime.onMessage.addListener((message, _, reply) => {
  load(String(message.page)).then(reply, err => reply({ error: err.message }))
  return true // the answer comes later
})
