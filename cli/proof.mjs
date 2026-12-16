// A proof that a transaction is in a block, which anybody can check without this
// site, without our code on a server, and later without the chain: only the hash
// of the block has to come from somewhere you trust, such as any explorer.
//
// The hashes are those of Tendermint2: the block hash is the root of a tree over
// the fields of the header, and one of those is the root of a tree over the
// transactions.
import { createHash } from 'node:crypto'

const sha = (...parts) => { const h = createHash('sha256'); for (const p of parts) h.update(p); return h.digest() }
const leaf = b => sha(Buffer.from([0]), b), inner = (a, b) => sha(Buffer.from([1]), a, b)
const split = n => { let k = 1; while (k * 2 < n) k *= 2; return k }

export function root(items) {
  if (!items.length) return null
  if (items.length === 1) return leaf(items[0])
  const k = split(items.length)
  return inner(root(items.slice(0, k)), root(items.slice(k)))
}

// path lists the neighbours on the way from item i to the root.
function path(items, i) {
  if (items.length === 1) return []
  const k = split(items.length)
  return i < k ? [...path(items.slice(0, k), i), { side: 'right', hash: root(items.slice(k)).toString('base64') }]
    : [...path(items.slice(k), i - k), { side: 'left', hash: root(items.slice(0, k)).toString('base64') }]
}
const climb = (item, steps) => steps.reduce((h, s) => s.side === 'right' ? inner(h, Buffer.from(s.hash, 'base64')) : inner(Buffer.from(s.hash, 'base64'), h), leaf(item))

// The parts of Amino, the encoding of Tendermint2, that a header needs.
function varint(n) {
  const out = []
  for (n = BigInt(n); n > 127n; n >>= 7n) out.push(Number(n & 127n) | 128)
  return Buffer.from([...out, Number(n)])
}
const none = Buffer.alloc(0)
const bytes = (field, b) => b.length ? Buffer.concat([varint(field << 3 | 2), varint(b.length), b]) : none
const number = (field, n) => BigInt(n) ? Buffer.concat([varint(field << 3), varint(n)]) : none
const signed = n => BigInt(n) * 2n // zigzag, for numbers that are never negative here
const b64 = s => Buffer.from(s ?? '', 'base64')

function time(iso) {
  const [, whole, part = ''] = /^(.*?)(?:\.(\d+))?Z$/.exec(iso)
  return Buffer.concat([number(1, Math.floor(Date.parse(`${whole}Z`) / 1000)), number(2, part.padEnd(9, '0'))])
}

export function headerHash(h) {
  const id = h.last_block_id ?? {}, parts = id.parts ?? {}
  const lastID = Buffer.concat([bytes(1, b64(id.hash)), bytes(2, Buffer.concat([number(1, signed(parts.total ?? 0)), bytes(2, b64(parts.hash))]))])
  return root([bytes(1, Buffer.from(h.version)), bytes(1, Buffer.from(h.chain_id)), number(1, signed(h.height)), time(h.time), number(1, signed(h.num_txs)), number(1, signed(h.total_txs)),
    bytes(1, Buffer.from(h.app_version ?? '')), lastID, ...[h.last_commit_hash, h.data_hash, h.validators_hash, h.next_validators_hash, h.consensus_hash, h.app_hash, h.last_results_hash].map(x => bytes(1, b64(x))),
    bytes(1, Buffer.from(h.proposer_address))])
}

export function prove(block, hash) {
  const txs = (block.block.data.txs ?? []).map(b64), hashes = txs.map(t => sha(t)), i = hashes.findIndex(h => h.toString('base64') === hash)
  if (i < 0) throw new Error('That transaction is not in this block')
  return { chain: block.block.header.chain_id, blockHash: block.block_meta.block_id.hash, header: block.block.header, tx: txs[i].toString('base64'), path: path(hashes, i) }
}

// verify works everything out again. It returns what went wrong, or null. It does
// not know whether the block hash is real: compare that with another source.
export function verify(p) {
  if (climb(sha(b64(p.tx)), p.path).toString('base64') !== p.header.data_hash) return 'The transaction does not belong to this header'
  if (headerHash(p.header).toString('base64') !== p.blockHash) return 'The header does not belong to this block hash'
  return null
}
