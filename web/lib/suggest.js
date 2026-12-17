// Finds the sentences of a text that a fact on chain can check. It matches words
// and numbers, without an AI model, so it misses things and it can be wrong: a
// person decides what becomes a claim. Used by the site, the MCP server and the
// command line.

// What a sentence must look like to be about a fact, by the name of the fact: a
// pattern for the sentence, and one for what follows the number. Without this,
// any port or version number next to the right word would count. It only holds for
// the realms in TRUSTED: anybody can report a fact with one of these names.
const ABOUT = {
  validators: [/\bvalidator/i, /^\s*(\w+\s+){0,2}validator|^[.,;)]?\s*$/i], 'registered-names': [/\b(regist\w*|terdaftar)\b/i, /^\s*(\w+\s+){0,2}(user)?(name|nama)/i],
  'names-open': [/^(?!.*registration system)(?=.*\b(user)?names?\b)(?=.*\b(regist|support|claim))(?=.*\b(can|cannot|can't|anyone|anybody|not|possible|open)\b)|(?=.*\bnama\b)(?=.*daftar)(?=.*\b(bisa|boleh|belum|tidak)\b)/i],
  'names-enforced': [/\b(only|hanya)\b.*\b(holder|owner|pemilik)\b.*\b(namespace|under|nama|name)\b/i],
  'wrapped-gnot': [/(?=.*(\bwrap|wugnot))(?=.*\b(supply|total|is wrapped|are wrapped|in all)\b)/i, /^\s*(\w+\s+)?w?u?gnot/i], proposals: [/\bgovdao\b.*\b(received|so far|in total|menerima)\b/i, /^\s*(\w+\s+)?proposal/i],
  't1-votes': [/\bT1\b/, /^\s*(vote|suara)/i], 't2-votes': [/\bT2\b/, /^\s*(vote|suara)/i], 't3-votes': [/\bT3\b/, /^\s*(vote|suara)/i],
  't1-target': [/\bT1\b.*\b(target|minimum)|\b(target|minimum)\b.*\bT1\b/i, /^\s*(T1\s+)?members/i],
  'run-allowlist': [/\bmaketx run\b|\ballowlist\b/i, /^\s*(\w+\s+)?address/i], 'validator-fee': [/\bvalidator|\bvaloper/i, /^\s*u?gnot/i], 'key-rotation-blocks': [/\bkey\b/i, /^\s*block/i],
  'creation-fee-gns': [/\bpool\b/i, /^\s*GNS\b/], 'router-fee-bps': [/\brouter\b/i], 'withdrawal-fee-bps': [/\bwithdraw|fees? (you )?(collect|claim)/i], 'unstaking-fee-bps': [/\bunstak|\bstaking rewards?\b/i],
  'coffee-price': [/\b(coffee|kopi)\b.*\b(costs?|seharga)\b/i],
}
// The unit in which a fact of ours is reported, where it has one. Amounts of GNOT
// are converted to it, and any other currency is not compared at all.
// ponytail: the units live here until facts carry their own (H13 in the analysis).
const UNIT = { 'validator-fee': 'ugnot', 'wrapped-gnot': 'gnot', 'creation-fee-gns': 'gns', 'coffee-price': '' }
const MONEY = /^\s*(?:wrapped\s+)?(?:w?(u?gnot)|(gns|usdc?|eur|idr|dollars?|euros?|rupiah))\b/i, SIGN = /(?:[$€£¥]|\b(?:rp|usd|eur|idr)\.?)\s*$/i
export const TRUSTED = ['sources', 'govern', 'pools', 'cafe']
const ours = key => new RegExp(`^gno\\.land/r/nym-kiniapp001/(${TRUSTED.join('|')})/v\\d+:`).test(key)
const DULL = new Set('a an the of in to is are be on at for and or with that this per it as by from you can yang di ke dari dan ini itu adalah'.split(' '))

const nameOf = key => key.slice(key.indexOf(':') + 1)
const wordsOf = text => (text.toLowerCase().match(/[\p{L}\p{N}]+/gu) ?? []).filter(w => !DULL.has(w))

// The patterns are bounded, so that no text can make them slow.
export function sentences(text) {
  return unwrap(text.replace(/```[\s\S]*?```/g, '\n\n')).replace(/`([^`\n]{0,300})`/g, '$1').replace(/\[([^[\]\n]{0,300})\]\([^()\s]{0,500}\)/g, '$1')
    .split(/(?<=[.!?])\s+(?=[\p{Lu}\p{N}"“])|\n+/u).map(s => s.replace(/^[\s#>*\-|]+/, '').trim()).filter(s => s.length > 8 && s.length <= 600)
}

// unwrap joins the lines of a paragraph, because docs often break lines in the
// middle of a sentence. Headings, lists, quotes and tables keep their lines.
function unwrap(text) {
  const out = []
  let open = false // the last line can go on
  for (const line of text.split('\n')) {
    const own = /^\s*([#>|]|[-*+]\s|\d+[.)]\s)/.test(line)
    if (open && !own && line.trim()) out.push(' ', line.trim())
    else out.push('\n', line)
    open = line.trim() !== '' && !/^\s*[#|]/.test(line)
  }
  return out.join('')
}

const NUMBER = /(?<![\w.{/-])(\d{1,3}(?:,\d{3})+|\d+)(\.\d+)?(?:\s?(%|percent\b|persen\b))?(?![\w}/-]|\.\d)/g

function numbersIn(sentence) {
  return [...sentence.matchAll(NUMBER)].map(m => ({ value: m[1].replace(/,/g, '') + (m[2] ?? ''), percent: !!m[3], at: m.index, end: m.index + m[0].length }))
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
  if (/(at most|up to|not exceed|maximum(?: of)?|no more than|paling banyak|maksimal)\s*$/.test(b)) return ['at-most', 0]
  if (/(less than|fewer than|below|under|kurang dari|di bawah)\s*$/.test(b)) return ['at-most', -1]
  return ['is', 0]
}

// millionth turns ugnot into GNOT without floats: 20000000 becomes 20.
const millionth = s => {
  const [whole, part = ''] = s.split('.'), digits = whole.padStart(7, '0')
  const out = `${digits.slice(0, -6).replace(/^0+(?=\d)/, '')}.${digits.slice(-6)}${part}`.replace(/\.?0+$/, '')
  return out === '' ? '0' : out
}

// million turns GNOT into ugnot the same way: 1.5 becomes 1500000.
const million = s => {
  const [whole, part = ''] = s.split('.'), rest = part.slice(6).replace(/0+$/, '')
  return `${whole}${part.slice(0, 6).padEnd(6, '0')}`.replace(/^0+(?=\d)/, '') + (rest && `.${rest}`)
}

export function holds(value, op, want) {
  const a = Number(value), b = Number(want)
  if (op === 'is') return value === want || (value !== '' && want !== '' && a === b)
  return op === 'at-least' ? a >= b : a <= b
}

// suggest returns, for each sentence, the facts that fit it, with the claim that
// the sentence makes about them. Sentences with a number that no fact covers come
// back without a fact.
export function suggest(text, facts) {
  const known = facts.filter(f => f.value !== '').map(f => ({ ...f, name: nameOf(f.key), ours: ours(f.key) })).sort((a, b) => b.ours - a.ours), out = []
  for (const sentence of sentences(text)) {
    const words = new Set(wordsOf(sentence)), numbers = numbersIn(sentence), found = []
    for (const f of known) {
      const about = f.ours && Object.hasOwn(ABOUT, f.name) ? ABOUT[f.name] : null
      // a fact without a pattern needs every word of its name in the sentence
      if (about ? !about[0].test(sentence) : !f.name.split(/[-_.]/).every(w => words.has(w) || words.has(`${w}s`) || words.has(w.replace(/s$/, '')))) continue
      if (/^(yes|no)$/.test(f.value)) {
        if (about && !numbers.length) found.push({ f, op: 'is', want: /\b(not|no longer|cannot|can't|never|nobody|tidak|belum)\b/i.test(sentence) ? 'no' : 'yes' })
        continue
      }
      if (!/^-?\d+(\.\d+)?$/.test(f.value)) continue
      const bps = f.name.endsWith('-bps')
      for (const n of numbers) {
        if (bps !== n.percent && !(bps && /^\s*(basis points?|bps)/i.test(sentence.slice(n.end)))) continue
        if (about?.[1] && !about[1].test(sentence.slice(n.end))) continue
        const after = MONEY.exec(sentence.slice(n.end)), said = SIGN.test(sentence.slice(0, n.at)) ? 'other' : (after?.[1] ?? after?.[2])?.toLowerCase()
        const unit = f.ours && Object.hasOwn(UNIT, f.name) ? UNIT[f.name] : null
        // a price in another currency says nothing about this fact, nor does the rest of the sentence
        if (unit !== null && said && said !== unit && !(/gnot$/.test(said) && /gnot$/.test(unit))) break
        const value = n.percent && bps ? times100(n.value) : unit && said && said !== unit ? (unit === 'gnot' ? millionth : million)(n.value) : n.value
        const [op, shift] = opBefore(sentence.slice(0, n.at))
        found.push({ f, op, want: shift && !value.includes('.') ? String(Number(value) + shift) : value })
        break
      }
    }
    const sure = found.some(x => x.f.ours) ? found.filter(x => x.f.ours) : found // ours win over strangers
    for (const { f, op, want } of sure.slice(0, 3)) out.push({ sentence, fact: f.key, factID: f.id, now: f.value, op, want, holds: holds(f.value, op, want) })
    if (!found.length && numbers.length) out.push({ sentence })
  }
  return out
}
