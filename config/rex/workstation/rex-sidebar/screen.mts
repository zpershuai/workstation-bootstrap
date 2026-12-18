import type { Panel, Plugin, Row } from './core.mts'

export const clean = (s: string) => s.replace(/\t/g, '  ').replace(/[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]/g, '')
function width(ch: string) {
  if (/\p{Mark}|\u200d/u.test(ch)) return 0
  return /[\u1100-\u115f\u2329\u232a\u2e80-\ua4cf\uac00-\ud7a3\uf900-\ufaff\ufe10-\ufe6f\uff01-\uff60\uffe0-\uffe6]|\p{Emoji_Presentation}|\p{Script=Han}/u.test(ch) ? 2 : 1
}
function fit(text: string, size: number) {
  let line = '', used = 0
  for (const ch of clean(text)) {
    used += width(ch)
    if (used > size) break
    line += ch
  }
  return line
}
export function wrap(text: string, size: number) {
  const lines: { text: string, color: number }[] = []
  for (const raw of text.slice(0, 80000).split('\n')) {
    const color = raw.startsWith('+') ? 114 : raw.startsWith('-') ? 203 :
      /^(#|@@)/.test(raw) ? 110 : 250
    let line = '', used = 0
    for (const ch of clean(raw)) {
      if (used + width(ch) > size) {
        lines.push({ text: line, color })
        line = ''
        used = 0
      }
      line += ch
      used += width(ch)
    }
    lines.push({ text: line, color })
  }
  if (text.length > 80000) lines.push({ text: '… preview truncated', color: 221 })
  return lines
}

export type Screen = {
  plugins: Plugin[], active: number, panel: Panel, rows: Row[], index: number,
  preview: string, expanded: boolean, scroll: number, notice: string, prompt: string,
}

const color = (n: number) => '\x1b[38;5;' + n + 'm'
const reset = '\x1b[0m'
export function render(s: Screen, cols: number, height: number) {
  const w = Math.max(4, cols - 2)
  const lines: string[] = []
  const line = (str = '', fg = 250, selected = false) =>
    lines.push((selected ? '\x1b[48;5;24;1m' : '') + color(fg) + ' ' + fit(str, w))
  const tabs: number[] = []
  let header = ' '
  for (const [i, plugin] of s.plugins.entries()) {
    const label = ' ' + (i + 1) + ' ' + plugin.title + ' '
    tabs.push(...Array(label.length + 1).fill(i))
    header += (i === s.active ? '\x1b[48;5;30;38;5;231;1m' : color(245)) + label + reset + ' '
  }
  if (tabs.length <= w) lines.push(header)
  else line(s.plugins[s.active].title + '  · Tab', 80)
  line(s.panel.title, 255)
  line(s.panel.summary, 80)
  const limit = Math.max(0, height - 6)
  const count = s.expanded ? 0 : Math.min(Math.max(1, s.rows.length), Math.ceil(limit * 0.48))
  const start = Math.max(0, Math.min(s.index - Math.floor(count / 2), s.rows.length - count))
  for (let i = start; i < start + count; i++) {
    const row = s.rows[i]
    if (!row) line(s.panel.empty, 245)
    else line(row.text, i === s.index ? 231 : row.color, i === s.index)
  }
  const selected = s.rows[s.index]
  const title = s.prompt ? 'Commit message' : selected?.title ?? selected?.text ?? 'Preview'
  const preview = wrap(s.preview, w)
  const space = Math.max(0, limit - count)
  const scroll = Math.max(0, Math.min(s.scroll, preview.length - space))
  line('─ ' + (preview.length > space ? (scroll + 1) + '/' + preview.length + '  ' : '') + title, 110)
  for (const item of preview.slice(scroll, scroll + space)) line(item.text, item.color)
  while (lines.length < height - 2) line()
  line(s.prompt || s.notice || s.panel.hints, s.prompt || s.notice ? 221 : 80)
  line(s.prompt ? 'Enter confirm   Esc cancel' :
    s.expanded ? '↑↓ scroll   Esc back   q quit' : '↵ zoom   Tab switch   ? help   q quit', 246)
  const frame = lines.slice(0, height).map((str, i) =>
    '\x1b[' + (i + 1) + ';1H' + str + '\x1b[K' + reset).join('')
  return { frame, start, count, scroll, tabs }
}
