// Writes the live status after every Kini badge in a Markdown file. It only sends
// the number of the article, never the text of the file.
const vscode = require('vscode')
const BADGE = /https:\/\/kini-live\.vercel\.app\/api\/badge\?([\w=&;]+)/g
const style = vscode.window.createTextEditorDecorationType({ after: { margin: '0 0 0 1em' } })
const known = new Map() // query -> { at, text, ok, about }

async function ask(query) {
  const old = known.get(query)
  if (old && Date.now() - old.at < 60000) return old
  let now = { at: Date.now(), text: 'Kini: no answer', ok: null, about: '' }
  try {
    const res = await fetch(`https://kini-live.vercel.app/api/check?${query}`, { signal: AbortSignal.timeout(10000) })
    const about = (await res.text()).trim()
    if (res.status === 200) now = { ...now, text: '✓ still true', ok: true, about }
    else if (res.status === 409) now = { ...now, text: '✗ a claim broke', ok: false, about }
    else if (res.status === 404) now = { ...now, text: '✗ no such claim', ok: false, about }
  } catch {} // offline: say so, and try again in a minute
  known.set(query, now)
  return now
}

async function update(editor) {
  if (editor?.document.languageId !== 'markdown') return
  const version = editor.document.version, marks = []
  for (const m of editor.document.getText().matchAll(BADGE)) {
    const query = new URLSearchParams(m[1].replace(/&amp;/g, '&')).toString(), s = await ask(query)
    const end = editor.document.lineAt(editor.document.positionAt(m.index).line).range.end
    const hoverMessage = new vscode.MarkdownString()
    hoverMessage.appendText(s.about || s.text) // as text: strangers write claims
    marks.push({ range: new vscode.Range(end, end), hoverMessage, renderOptions: { after: { contentText: s.text, color: new vscode.ThemeColor(s.ok ? 'testing.iconPassed' : s.ok === false ? 'testing.iconFailed' : 'descriptionForeground') } } })
  }
  if (editor.document.version === version) editor.setDecorations(style, marks)
}

exports.activate = context => {
  const now = () => update(vscode.window.activeTextEditor), timer = setInterval(now, 60000)
  context.subscriptions.push(style, vscode.window.onDidChangeActiveTextEditor(now), vscode.workspace.onDidSaveTextDocument(now), { dispose: () => clearInterval(timer) })
  now()
}
exports.deactivate = () => {}
