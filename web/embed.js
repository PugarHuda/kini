// Puts the status of Kini claims next to the sentences of any page:
//
//   <span data-kini="11.2">A signing key can be replaced every 600 blocks</span>
//   <script src="https://kini-live.vercel.app/embed.js" async></script>
//
// data-kini is an article, or an article and a claim. Add data-net="onyx" for the
// testnet. Works on every site that allows a script, and changes nothing else.
(async () => {
  const site = new URL(document.currentScript.src).origin // only there until the first await
  const LOOK = { 200: ['✓', 'holds', '#0b6e4f'], 409: ['✗', 'does not hold', '#c8102e'], 404: ['?', 'is not on Kini', '#5a6780'] }
  for (const node of document.querySelectorAll('[data-kini]')) {
    const [, a, c] = /^([1-9]\d{0,8})(?:\.([1-9]\d{0,8}))?$/.exec(node.dataset.kini) ?? []
    if (!a) continue
    const q = new URLSearchParams({ a, ...c && { c }, ...node.dataset.net === 'onyx' && { net: 'onyx' } })
    try {
      const res = await fetch(`${site}/api/check?${q}`), look = LOOK[res.status]
      if (!look) continue // the chain did not answer: say nothing rather than something old
      const mark = Object.assign(document.createElement('a'), { href: `${site}/${node.dataset.net === 'onyx' ? '?net=onyx' : ''}#${a}`, textContent: ` ${look[0]}`, title: `${(await res.text()).trim()}\nChecked on gno.land by Kini` })
      mark.style.cssText = `color:${look[2]};text-decoration:none;font-weight:700`
      mark.setAttribute('aria-label', `This ${look[1]}, checked on gno.land by Kini`)
      node.append(mark)
    } catch {}
  }
})()
