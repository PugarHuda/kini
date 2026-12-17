// The rules of claim/claim.gno again, so a page can work out what a claim would
// say about another value. check.mjs holds both against the tables in SPEC.md.

// parts reads a plain decimal as a whole number and how many digits follow the point.
function parts(s) {
  const m = /^(-?\d+)(?:\.(\d+))?$/.exec(s ?? '')
  return m && { n: BigInt(m[1] + (m[2] ?? '')), places: m[2]?.length ?? 0 }
}

// minus returns a - b, exactly, as text. It is null when one side is no number.
export function minus(a, b) {
  const x = parts(a), y = parts(b)
  if (!x || !y) return null
  const places = Math.max(x.places, y.places)
  const d = x.n * 10n ** BigInt(places - x.places) - y.n * 10n ** BigInt(places - y.places)
  const digits = String(d < 0n ? -d : d).padStart(places + 1, '0')
  const text = places ? `${digits.slice(0, -places)}.${digits.slice(-places)}`.replace(/\.?0+$/, '') : digits
  return (d < 0n ? '-' : '') + text
}

const least = (a, b) => { const d = minus(a, b); return d === null ? 'NO DATA' : d[0] === '-' ? 'NO LONGER TRUE' : 'TRUE' }

// evaluate is Evaluate in claim.gno, for a value that was reported just now.
export function evaluate(value, op, want) {
  if (op === 'at-least') return least(value, want)
  if (op === 'at-most') return least(want, value)
  if (op === 'within') {
    const at = want.indexOf('..'), low = want.slice(0, at), high = want.slice(at + 2)
    if (at < 0 || least(high, low) !== 'TRUE') return 'NO DATA'
    const below = least(value, low)
    return below === 'TRUE' ? least(high, value) : below
  }
  if (op !== 'is' && op !== 'is-not') return 'NO DATA'
  return (value === want || minus(value, want) === '0') === (op === 'is') ? 'TRUE' : 'NO LONGER TRUE'
}

const not = s => ({ 'TRUE': 'NO LONGER TRUE', 'NO LONGER TRUE': 'TRUE' })[s] ?? s

// conclude is Conclude in claim.gno.
export function conclude(premises) {
  if (!premises.length) return 'NO DATA'
  if (premises.some(p => p === 'NO LONGER TRUE' || p === 'UNSUPPORTED')) return 'UNSUPPORTED'
  return premises.includes('NO DATA') ? 'NO DATA' : premises.includes('STALE') ? 'STALE' : 'TRUE'
}

// whatIf says which claims would change if a fact were reported with another value:
// first those about the fact, then every conclusion above them.
export function whatIf(articles, key, value) {
  const claims = new Map(articles.flatMap(a => a.claims.map(c => [`${a.id}.${c.n}`, { ...c, article: a }]))), done = new Map()
  const of = id => {
    if (done.has(id)) return done.get(id)
    const c = claims.get(id)
    let out = c?.status
    if (c?.restsOn) out = conclude(c.restsOn.map(p => {
      const s = of(`${p.article}.${p.n}`) ?? p.status ?? 'UNSUPPORTED' // without a status its author removed it
      return p.not && p.status ? not(s) : s
    }))
    else if (c?.fact === key || c?.wantFact === key) {
      const now = c.fact === key ? value : c.now, want = c.wantFact === key ? value : c.want
      // ponytail: a claim about two facts keeps STALE, because the age of the other one is not in the JSON
      out = now === undefined || want === '' ? 'NO DATA' : c.wantFact && c.status === 'STALE' ? 'STALE' : evaluate(now, c.op, want)
    }
    done.set(id, out)
    return out
  }
  return [...claims].map(([id, c]) => ({ ...c, id, then: of(id) })).filter(c => c.then !== c.status)
}

// margin says how far the value is from where the claim changes: which way it
// has to move, and by how much. It is null when no distance makes sense.
export function margin(c) {
  if (c.now === undefined || !c.want || (c.status !== 'TRUE' && c.status !== 'NO LONGER TRUE')) return null
  const holds = c.status === 'TRUE', [low, high] = c.op === 'within' ? c.want.split('..') : c.op === 'at-least' ? [c.want] : c.op === 'at-most' ? [undefined, c.want] : []
  const down = low === undefined ? null : minus(c.now, low), up = high === undefined ? null : minus(high, c.now)
  const sides = [['down', down], ['up', up]].filter(([, by]) => by !== null && (by[0] !== '-') === holds)
  if (!sides.length) return null
  const [way, by] = sides.sort((a, b) => Number(a[1]) - Number(b[1]))[0], size = by.replace('-', ''), now = Math.abs(Number(c.now))
  return { holds, way: holds ? way : way === 'down' ? 'up' : 'down', by: size, share: now ? 100 * Number(size) / now : null }
}

// wordFor is the status in words. A claim that was wrong from the start is "not
// true": "no longer" would say that it once was.
export function wordFor(c) {
  if (c.status !== 'NO LONGER TRUE' || c.until) return c.status.toLowerCase()
  const ever = !c.flips || c.flips[0]?.[0] !== c.added || c.flips.some(([, s]) => s === 'TRUE')
  return ever && c.flips ? 'no longer true' : 'not true' // the list of articles comes without flips
}

// events are the moments at which the claims of an article changed, newest first:
// blocks for data, a time for a deadline that passed.
export function events(article, now = Date.now()) {
  return article.claims.flatMap(c => {
    const out = (c.flips ?? []).slice(1).map(([height, to], i) => ({ height, from: c.flips[i][1], to }))
    if (c.status === 'STALE' && c.maxAge && c.reported && !c.wantFact) out.push({ height: c.reported + c.maxAge + 1, from: c.flips?.at(-1)?.[1] ?? 'TRUE', to: 'STALE' })
    if (c.until && Date.parse(c.until) <= now) out.push({ time: c.until, from: 'TRUE', to: 'NO LONGER TRUE' })
    return out.map(e => ({ ...e, article: article.id, title: article.title, n: c.n, text: c.text }))
  }).sort((a, b) => (b.height ?? 0) - (a.height ?? 0))
}
