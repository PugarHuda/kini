// Marks sentences on a docs page. Everything from the chain goes in as text.
(async () => {
  const node = (tag, className, ...kids) => { const n = document.createElement(tag); n.className = className; n.append(...kids); return n }
  const page = location.origin + location.pathname.replace(/\/$/, '')
  const got = await chrome.runtime.sendMessage({ page })
  const panel = node('aside', 'kini-panel')
  if (!got || got.error) return
  const { suggest } = await import(chrome.runtime.getURL('suggest.js'))
  let fits = 0, not = 0
  for (const e of (document.querySelector('main, article') ?? document.body).querySelectorAll('p, li, td, dd, blockquote, div')) {
    if (e.querySelector('p, li, div, ul, ol, table, pre, h1, h2, h3') || e.textContent.length > 3000) continue // the innermost block only
    for (const s of suggest(e.textContent, got.facts)) {
      if (!s.fact) continue
      s.holds ? fits++ : not++
      const name = s.fact.slice(s.fact.indexOf(':') + 1)
      const mark = node('a', `kini-mark ${s.holds ? 'kini-fits' : 'kini-not'}`, s.holds ? '✓' : '?')
      mark.href = `${got.site}#f/${s.factID}`
      mark.target = '_blank'
      mark.rel = 'noopener'
      mark.title = `Kini: ${name} is ${s.now} on chain now. ${s.holds ? 'This fits.' : 'This may not fit. The match is by words and numbers, so judge for yourself.'}`
      e.append(' ', mark)
    }
  }
  if (!fits && !not && !got.articles.length) return
  panel.append(node('strong', '', 'Kini'), node('p', '', `${fits} fit the chain, ${not} may not.`))
  for (const a of got.articles) {
    const link = node('a', '', a.title)
    link.href = `${got.site}#${a.id}`
    link.target = '_blank'
    link.rel = 'noopener'
    panel.append(node('p', '', link), node('ul', '', ...a.claims.map(c => node('li', c.status === 'TRUE' ? 'kini-fits' : 'kini-not', `${c.status}: ${c.text}`))))
  }
  const close = node('button', '', 'Close')
  close.onclick = () => panel.remove()
  panel.append(close)
  document.body.append(panel)
})()
