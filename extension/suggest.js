// Finds the sentences of a text that a fact on chain can check. It matches words
// and numbers, without an AI model, so it misses things and it can be wrong: a
// person decides what becomes a claim. Used by the site, the MCP server and the
// command line.

// More words for a fact, in English and Indonesian, by its name.
const WORDS = {
  validators: 'validator validators', 'registered-names': 'name names registered username usernames namespace namespaces nama terdaftar',
  'names-open': 'register name names anyone username open daftar nama', 'names-enforced': 'namespace deploy under name names holder owner only',
  'wrapped-gnot': 'wrapped wugnot gnot', 't1-votes': 't1 vote votes member power suara', 't2-votes': 't2 vote votes member power suara',
  't3-votes': 't3 vote votes member power suara', 't1-target': 't1 members target least', proposals: 'proposal proposals govdao usulan',
  'run-allowlist': 'maketx run script scripts allowlist list addresses', 'validator-fee': 'validator operator fee register registering cost biaya',
  'key-rotation-blocks': 'signing key rotate rotation replace replaced blocks', 'creation-fee-gns': 'pool create creating creation fee cost gns',
  'withdrawal-fee-bps': 'withdrawal withdraw swap fees collect keeps fee', 'router-fee-bps': 'router swap fee', 'unstaking-fee-bps': 'staking unstaking rewards fee keeps',
  'gns-per-gnot': 'price gns gnot', 'gnot-in-gns-pool': 'pool gnot liquidity holds', 'coffee-price': 'coffee price costs kopi harga',
}
const DULL = new Set('a an the of in to is are be on at for and or with that this per it as by from you can yang di ke dari dan ini itu adalah'.split(' '))

const nameOf = key => key.slice(key.indexOf(':') + 1)
const wordsOf = text => (text.toLowerCase().match(/[\p{L}\p{N}]+/gu) ?? []).filter(w => !DULL.has(w))

// The patterns are bounded, so that no text can make them slow.
export function sentences(text) {
  return text.replace(/```[\s\S]*?```/g, ' ').replace(/`([^`\n]{0,300})`/g, '$1').replace(/\[([^[\]\n]{0,300})\]\([^()\s]{0,500}\)/g, '$1')
    .split(/(?<=[.!?])\s+(?=[\p{Lu}\p{N}"“])|\n+/u).map(s => s.replace(/^[\s#>*\-|]+/, '').trim()).filter(s => s.length > 8 && s.length <= 600)
}

const NUMBER = /(?<![\w.{/-])(\d{1,3}(?:,\d{3})+|\d+)(\.\d+)?(?:\s?(%|percent\b|persen\b))?(?![\w}/-]|\.\d)/g

function numbersIn(sentence) {
  return [...sentence.matchAll(NUMBER)].map(m => ({ value: m[1].replace(/,/g, '') + (m[2] ?? ''), percent: !!m[3], at: m.index }))
}

// times multiplies a plain decimal by 100 without floats.
const times100 = s => {
  const [whole, part = ''] = s.split('.'), p = part.padEnd(2, '0')
  const out = `${whole}${p.slice(0, 2)}`.replace(/^0+(?=\d)/, ''), rest = p.slice(2).replace(/0+$/, '')
  return rest ? `${out}.${rest}` : out
}

function opBefore(before) {
  const b = before.toLowerCase().slice(-32)
  if (/(at least|minimum(?: of)?|no fewer than|no less than|sedikitnya|minimal|paling sedikit)\s*$/.test(b)) return ['at-least', 0]
  if (/(more than|over|above|lebih dari|di atas)\s*$/.test(b)) return ['at-least', 1]
  if (/(at most|up to|maximum(?: of)?|no more than|paling banyak|maksimal)\s*$/.test(b)) return ['at-most', 0]
  if (/(less than|fewer than|below|under|kurang dari|di bawah)\s*$/.test(b)) return ['at-most', -1]
  return ['is', 0]
}

export function holds(value, op, want) {
  const a = Number(value), b = Number(want)
  if (op === 'is') return value === want || (value !== '' && want !== '' && a === b)
  return op === 'at-least' ? a >= b : a <= b
}

// suggest returns, for each sentence, the fact that fits it best, with the claim
// that the sentence makes about it. Sentences with a number that no fact covers
// come back without a fact.
export function suggest(text, facts) {
  const known = facts.filter(f => f.value !== '').map(f => {
    const name = nameOf(f.key)
    return { ...f, name, own: new Set(name.split(/[-_.]/)), words: new Set([...name.split(/[-_.]/), ...(WORDS[name] ?? '').split(' ')].filter(Boolean)) }
  })
  const out = []
  for (const sentence of sentences(text)) {
    const words = new Set(wordsOf(sentence)), numbers = numbersIn(sentence)
    let best = null
    for (const f of known) {
      const hits = [...f.words].filter(w => words.has(w) || words.has(w + 's')).length
      const named = [...f.own].filter(w => words.has(w) || words.has(w + 's') || words.has(w.replace(/s$/, ''))).length / f.own.size
      const yes = /^(yes|no)$/.test(f.value), numeric = /^-?\d+(\.\d+)?$/.test(f.value)
      if (hits < 2 && named < 1) continue
      let claim = null
      if (yes) {
        if (numbers.length) continue
        claim = { op: 'is', want: /\b(not|no longer|cannot|can't|never|nobody|tidak|belum)\b/i.test(sentence) ? 'no' : 'yes' }
      } else if (numeric && numbers.length) {
        const bps = f.name.endsWith('-bps')
        const usable = numbers.filter(n => n.percent === bps || (bps && /basis points?/i.test(sentence)))
        if (!usable.length) continue
        const n = usable.map(n => ({ ...n, value: n.percent && bps ? times100(n.value) : n.value })).sort((a, b) => Math.abs(a.value - f.value) - Math.abs(b.value - f.value))[0]
        const [op, shift] = opBefore(sentence.slice(0, n.at))
        claim = { op, want: shift && !n.value.includes('.') ? String(Number(n.value) + shift) : n.value }
      } else continue
      const score = hits + 2 * named
      if (!best || score > best.score) best = { score, claim, f }
    }
    if (best) out.push({ sentence, fact: best.f.key, factID: best.f.id, now: best.f.value, ...best.claim, holds: holds(best.f.value, best.claim.op, best.claim.want) })
    else if (numbers.length) out.push({ sentence })
  }
  return out
}
