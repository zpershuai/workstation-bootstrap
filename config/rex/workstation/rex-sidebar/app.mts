import { execFile } from 'node:child_process'
import { join } from 'node:path'
import { stdin, stdout } from 'node:process'
import { changes } from './plugins/changes.mts'
import { openspec } from './plugins/openspec.mts'
import { reason, run, type Panel } from './core.mts'
import { render, type Screen } from './screen.mts'

const plugins = [changes, openspec]
const [initial, rex, anchor] = process.argv.slice(2)
const block = process.env.REX_BLOCK
let target = anchor
let cwd = process.cwd()
const empty = (message: string): Panel => ({
  title: cwd, summary: message, rows: [], empty: '', hints: 'r refresh',
})
const state: Screen = {
  plugins, active: Math.max(0, plugins.findIndex(p => p.id === initial)),
  panel: empty('Loading…'), rows: [], index: 0, scroll: 0, preview: '',
  expanded: false, prompt: '', notice: '',
}
let screen: ReturnType<typeof render>
let noticeUntil = 0
let help = false
let commit: undefined | ((msg: string) => Promise<string>)
let message = '', confirming = false
const folded = new Set<string>()
const selections = new Map<number, string>()

function notify(text: string) {
  state.notice = text
  noticeUntil = Date.now() + 4500
}
function draw() {
  if (Date.now() > noticeUntil) state.notice = ''
  const next = render(state, stdout.columns || 48, stdout.rows || 32)
  state.scroll = next.scroll
  if (next.frame !== screen?.frame) stdout.write(next.frame)
  screen = next
}
function exit() {
  stdin.setRawMode(false)
  stdout.write('\x1b[?1000l\x1b[?1006l\x1b[?2004l\x1b[0m\x1b[?25h\x1b[?1049l')
  process.exit(0)
}

async function preview() {
  if (help) {
    state.preview = [
      '1 / 2   Changes / OpenSpec', 'Tab     switch plugin', 'j k ↑ ↓ select row',
      'Enter   expand preview', 'J K     scroll preview', 'r       refresh', 'q       close',
      '', '# Changes', '✓ index    ○ working tree', 'Space   stage or unstage file',
      'c       commit staged changes', '', '# OpenSpec', 'Space   fold change or toggle task',
      'a v x   copy apply, verify or archive command for your agent', '', 'Esc     return',
    ].join('\n')
    return
  }
  const row = state.rows[state.index]
  if (row) selections.set(state.active, row.id)
  try { state.preview = await row?.preview?.() ?? '' }
  catch (err) { state.preview = reason(err) }
}

function selectRows() {
  const selected = selections.get(state.active) ?? state.panel.initialId
  state.rows = state.panel.rows.filter(row => !row.group || row.id === row.group || !folded.has(row.group))
    .map(row => row.group === row.id && folded.has(row.id) ? { ...row, text: row.text.replace(/^▾/, '▸') } : row)
  const index = state.rows.findIndex(row => row.id === selected)
  state.index = index >= 0 ? index : Math.max(0, Math.min(state.index, state.rows.length - 1))
  if (index < 0) state.scroll = 0
}

function resetView() {
  help = state.expanded = confirming = false
  commit = undefined
  state.prompt = state.notice = message = ''
  state.index = state.scroll = 0
}

async function refresh(select?: string) {
  if (rex && block) {
    const args = ['--autostart=false', 'do', '-b', block, join(import.meta.dirname, 'context.lua'), '--json']
    if (target) args.push('target=' + target)
    if (select) args.push('select=' + select)
    const ctx = JSON.parse(await run('/', rex, args))
    if (ctx.name === 'hide') exit()
    if (ctx.paused) return
    if (ctx.cwd && ctx.cwd !== cwd) {
      cwd = ctx.cwd
      selections.clear()
      folded.clear()
      resetView()
    }
    target = ctx.target ?? target
    select = ctx.name
  }
  const index = plugins.findIndex(p => p.id === select)
  if (index >= 0 && index !== state.active) {
    state.active = index
    resetView()
  }
  if (commit) return
  try { state.panel = await plugins[state.active].load(cwd) }
  catch (err) { state.panel = empty(reason(err)) }
  selectRows()
  await preview()
}

function copy(command: string) {
  return new Promise<void>((resolve, reject) => {
    const child = execFile('/usr/bin/pbcopy', [], err => err ? reject(err) : resolve())
    child.stdin?.on('error', reject).end(command)
  })
}

async function input(key: string) {
  if (key === '\x03') exit()
  if (commit) {
    if (key === '\x1b') { resetView(); return refresh() }
    if (key === '\r' && message.trim()) {
      if (confirming) {
        const submit = commit, messageToCommit = message.trim()
        resetView()
        state.prompt = 'Committing…'
        draw()
        try { notify(await submit(messageToCommit)) }
        catch (err) { notify(reason(err)) }
        finally { state.prompt = '' }
        return refresh()
      }
      confirming = true
    } else if (!confirming) {
      if (key === '\x7f') message = [...message].slice(0, -1).join('')
      else if (!/[\x00-\x1f\x7f]/.test(key)) message += key
    }
    state.prompt = confirming ? 'Commit staged changes?' : 'Message › ' + message
    state.preview = message
    state.scroll = confirming ? 0 : Number.MAX_SAFE_INTEGER
    return
  }
  if (key === 'q') exit()
  if (key === '?' || key === '\x1b') {
    help = key === '?' && !help
    state.expanded = help
    state.scroll = 0
    return preview()
  }
  const mouse = key.match(/^\x1b\[<(\d+);(\d+);(\d+)M$/)
  let pick = -1
  if (mouse) {
    const [, button, x, y] = mouse.map(Number)
    if (button === 0 && y === 1) {
      const tab = screen.tabs[x - 2]
      if (tab !== undefined) return refresh(plugins[tab].id)
    }
    const inList = y >= 4 && y < 4 + screen.count
    if (button === 0 && inList) pick = screen.start + y - 4
    if (button === 64) key = inList ? 'k' : 'K'
    if (button === 65) key = inList ? 'j' : 'J'
  }
  if (key === '\t') return refresh(plugins[(state.active + 1) % plugins.length].id)
  if (/^[1-9]$/.test(key) && plugins[+key - 1]) return refresh(plugins[+key - 1].id)
  if (key === 'r') return refresh()
  if (key === '\r' && !help) {
    state.expanded = !state.expanded
    state.scroll = 0
    return
  }
  const step = ['j','\x1b[B'].includes(key) ? 1 : ['k','\x1b[A'].includes(key) ? -1 : 0
  if (key === 'J' || key === 'K' || state.expanded) {
    state.scroll += key === 'J' ? 3 : key === 'K' ? -3 : step
    return
  }
  if (step || pick >= 0) {
    state.index = Math.max(0, Math.min(state.rows.length - 1, pick >= 0 ? pick : state.index + step))
    state.scroll = 0
    return preview()
  }
  const row = state.rows[state.index]
  if (!row) return
  if (key === 'c' && 'beginCommit' in state.panel) {
    if (!state.panel.beginCommit) return notify('Stage files first')
    commit = await state.panel.beginCommit()
    state.prompt = 'Message › '
    state.preview = ''
    return
  }
  if (key === ' ') {
    if (row.toggle) {
      const result = await row.toggle()
      notify(result)
      if (row.selectAfterToggle) selections.set(state.active, row.selectAfterToggle)
      return refresh()
    }
    if (row.id === row.group) {
      if (folded.has(row.id)) folded.delete(row.id)
      else folded.add(row.id)
      selectRows()
    }
  }
  const command = state.panel.commands?.(row)?.[key]
  if (command && typeof command === 'string') {
    await copy(command)
    notify('Copied ' + command)
  }
}

if (!stdin.isTTY || !stdout.isTTY) throw Error('Open in a terminal')
stdin.setRawMode(true)
stdin.setEncoding('utf8')
stdout.write('\x1b[?1049h\x1b[?25l\x1b[?1000h\x1b[?1006h\x1b[?2004h')
draw()
let queue = Promise.resolve()
let pending = 0
function enqueue(work: () => Promise<void>) {
  pending++
  queue = queue.then(work).catch(err => notify(reason(err))).finally(() => { pending--; draw() })
}
enqueue(() => refresh())
setInterval(() => { if (!pending) enqueue(() => refresh()) }, 1500)
stdout.on('resize', draw)
process.on('SIGTERM', exit)
process.on('SIGHUP', exit)
let paste = false
stdin.on('data', (data: string) => {
  for (const key of data.match(/\x1b\[[0-9;<]*[A-Za-z~]|./gsu) ?? []) {
    if (key === '\x1b[200~') paste = true
    else if (key === '\x1b[201~') paste = false
    else if (!paste) enqueue(() => input(key))
  }
})
