// End-to-end check of the site in a real browser, against the chain it reads.
//   node scripts/e2e.mjs [base url]   (needs the playwright package)
// Without a url it serves web/ itself. Every page must render a heading and throw
// nothing, and the tools that need no wallet must answer as a reader would see.
import { createServer } from 'node:http'
import { readFile } from 'node:fs/promises'
import { extname, join, resolve, sep } from 'node:path'
import { chromium } from 'playwright'

const root = resolve(import.meta.dirname, '..', 'web')
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png', '.webmanifest': 'application/manifest+json', '.txt': 'text/plain' }
let base = process.argv[2], server
if (!base) {
  server = createServer(async (req, res) => {
    let body, file
    try {
      file = resolve(root, '.' + sep + (decodeURIComponent(new URL(req.url, 'http://x').pathname).replace(/^[/\\]+/, '') || 'index.html'))
      if (!file.startsWith(root + sep)) throw new Error('outside web/')
      body = await readFile(file)
    } catch { return res.writeHead(404).end() }
    res.writeHead(200, { 'content-type': TYPES[extname(file)] ?? 'application/octet-stream' }).end(body)
  })
  await new Promise(ok => server.listen(0, '127.0.0.1', ok))
  base = `http://127.0.0.1:${server.address().port}/index.html`
}

const browser = await chromium.launch(process.env.CHANNEL ? { channel: process.env.CHANNEL } : {}) // CHANNEL=chrome uses an installed Chrome
const page = await browser.newPage()
const thrown = []
page.on('pageerror', e => thrown.push(e.message))
const failures = []
const check = (ok, what) => { if (!ok) failures.push(what); console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}`) }
const heading = async hash => {
  await page.goto('about:blank') // a new document each time, so no heading is left from the page before
  await page.goto(`${base}${hash}`)
  await page.waitForFunction(() => document.querySelector('main h1') && !/Reading the chain|Membaca chain/.test(document.querySelector('main').textContent), null, { timeout: 30000 }).catch(() => {})
  return (await page.locator('main h1').first().textContent().catch(() => '')) ?? ''
}

for (const hash of ['#', '#status', '#f', '#f/2', '#check', '#new', '#1', '#8', '#h/8']) {
  const h1 = await heading(hash)
  check(h1 && !/Cannot read|Tidak bisa membaca/.test(h1), `${hash} shows "${h1.slice(0, 50)}"`)
}
check(/no such|not found|tidak ditemukan|tidak ada/i.test(await heading('#999999')), 'a missing article says so')

// Check a text: a sentence that the chain contradicts is caught.
await heading('#check')
await page.locator('main textarea').fill('Registering a name is not currently supported.')
await page.locator('main button').first().click()
await page.waitForTimeout(2000)
check(/names-open/.test(await page.locator('main').textContent()), 'check a text finds the fact behind a sentence')

// What if: a value that breaks the claims says how many.
await heading('#f/2')
const field = page.locator('main input').first()
await field.fill('11')
check(/[1-9]\d* (claims would change|klaim akan berubah)/.test(await page.locator('main').textContent()), 'what if names the claims that 11 would break')

// The switch to the other language changes the menu.
const before = await page.locator('nav').textContent()
await page.locator('nav button').click()
await page.waitForFunction(old => document.querySelector('nav').textContent !== old, before, { timeout: 5000 }).catch(() => {})
check((await page.locator('nav').textContent()) !== before, 'the language switch changes the menu')

// Replay: the slider moves into the past without a wallet.
await heading('#8')
await page.locator('main details summary').first().click()
await page.locator('main input[type=range]').evaluate(r => { r.value = 0; r.dispatchEvent(new Event('input')) })
await page.waitForTimeout(3000)
check(/Block \d+/.test(await page.locator('main details').first().textContent()), 'replay shows an earlier block')

// The author is shown by the username they registered on gno.land.
await heading('#8')
await page.waitForFunction(() => /@nym-kiniapp001/.test(document.querySelector('main').textContent), null, { timeout: 15000 }).catch(() => {})
check(/@nym-kiniapp001/.test(await page.locator('main').textContent()), 'the author is shown by username')

// A reader who comes back sees which claims changed since their last visit.
await page.evaluate(() => localStorage.setItem('seen https://rpc.gno.land 8', JSON.stringify({ status: { 1: 'NO LONGER TRUE', 2: 'UNSUPPORTED' }, at: Date.now() - 86400000 })))
await heading('#8')
check(/(Since your last visit|Sejak kunjunganmu terakhir).*: 1, 2\./.test(await page.locator('main').textContent()) && await page.locator('main li.fresh').count() > 0, 'a returning reader sees what changed since their visit')

// The note stays when the page is drawn again, here by switching the language.
await page.locator('nav button').click()
await page.waitForTimeout(1500)
check(await page.locator('main .notice').count() === 1 && await page.locator('main .changed').count() === 2, 'the note about the last visit survives a redraw')

// What the browser kept is the reader's to change, so nonsense in it is ignored.
await page.evaluate(() => localStorage.setItem('seen https://rpc.gno.land 8', '{not json'))
check(/Break this article/.test(await heading('#8')), 'a broken record of the last visit does not break the article')

// A block is also said as a time. The page does not wait for the newest block, and
// the time moves on while the page stays open.
let ahead = 0
await page.route('**/status', async route => {
  const res = await route.fetch(), json = await res.json()
  json.result.sync_info.latest_block_height = String(Number(json.result.sync_info.latest_block_height) + ahead)
  await new Promise(ok => setTimeout(ok, 4000))
  await route.fulfill({ response: res, json })
})
const began = Date.now()
await heading('#f')
check(Date.now() - began < 4000, 'a slow node status does not hold up the page')
const age = () => page.locator('main time.ago').first().textContent()
await page.waitForFunction(() => /ago|now|lalu|saja/.test(document.querySelector('main time.ago')?.textContent), null, { timeout: 15000 }).catch(() => {})
const young = await age()
ahead = 230000 // ten days of blocks
await page.waitForFunction(old => document.querySelector('main time.ago').textContent !== old, young, { timeout: 40000 }).catch(() => {})
check(young && /\d\d (days ago|hari yang lalu)/.test(await age()), `the time moves on in an open page ("${young}" to "${await age()}")`)
await page.unroute('**/status')

// The testnet, where Kini reads realms of other teams.
const onyx = await heading('?net=onyx#15')
check(/other teams/.test(onyx) && /guildhall-escrow/.test(await page.locator('main').textContent()), `the testnet article on other teams' realms reads them ("${onyx.slice(0, 40)}")`)

// The search on the front page reads the claims, not only the titles.
await heading('#')
await page.locator('main input[type=search]').fill('calm')
const shown = await page.locator('main ul.list').first().locator(':scope > li:visible').allTextContents()
check(shown.length === 1 && /Break this article/.test(shown[0]), `searching a word of a claim finds its article (${shown.length} shown)`)

check(!thrown.length, `no errors thrown${thrown.length ? `: ${thrown.join(' | ')}` : ''}`)
await browser.close()
server?.close()
if (failures.length) { console.error(`${failures.length} failed`); process.exit(1) }
