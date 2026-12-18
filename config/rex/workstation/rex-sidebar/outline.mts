import { changes } from './plugins/changes.mts'
import { openspec } from './plugins/openspec.mts'
import { reason, type Panel, type Row } from './core.mts'

export type Mode = 'changes' | 'openspec'
export type Request = { action: string, id?: string, message?: string, revision: number }

function outline(panel: Panel, mode: Mode) {
  const groups = new Map<string, { id: string, name: string, done?: number, total?: number,
    commands?: Record<string,string>, items: object[] }>()
  for (const row of panel.rows) {
    const info = row.outline
    if (!info) continue
    if (mode === 'openspec' && row.id === row.group) {
      groups.set(row.id, { id: row.id, name: info.label, done: info.done, total: info.total,
        commands: panel.commands?.(row), items: [] })
      continue
    }
    const group = mode === 'openspec' ? row.group! : row.id.startsWith('index:') ? 'Staged'
      : info.status === '?' ? 'Untracked' : 'Changes'
    if (!groups.has(group)) groups.set(group, { id: group, name: group, items: [] })
    groups.get(group)!.items.push({ id: row.id, label: info.label, status: info.status, toggle: !!row.toggle })
  }
  const order = ['Staged', 'Changes', 'Untracked']
  const result = [...groups.values()]
  return mode === 'openspec' ? result : result.sort((a,b) => order.indexOf(a.id) - order.indexOf(b.id))
}

// Only callbacks from the current snapshot can modify disk. The UI never provides a path or a command.
export class Inspector {
  mode: Mode
  cwd = ''
  panel?: Panel
  selected?: Row
  revision = 0
  private signature = ''
  private commit?: (message: string) => Promise<string>
  private message = ''
  private notice = ''

  constructor(mode: Mode) { this.mode = mode }

  async update(cwd: string, request?: Request) {
    if (this.cwd !== cwd) {
      this.cwd = cwd
      this.selected = this.commit = undefined
      this.notice = this.message = ''
      this.panel = undefined
    }
    if (request) {
      this.notice = ''
      try {
        if (!this.panel || request.revision !== this.revision) throw Error('View changed. Review and retry.')
        await this.act(request)
      } catch (err) { this.notice = reason(err) }
    }
    if (!this.commit) {
      try { this.panel = await (this.mode === 'changes' ? changes : openspec).load(cwd) }
      catch (err) {
        this.panel = { title: cwd.split('/').pop() || cwd, summary: '', empty: reason(err), hints: '', rows: [] }
      }
    }
    const panel = this.panel!
    this.selected = panel.rows.find(row => row.id === this.selected?.id)
    let preview: string | undefined
    if (this.selected?.preview) {
      try {
        const source = await this.selected.preview()
        preview = source.length > 80000 ? source.slice(0, 80000) + '\n… Preview truncated' : source
      } catch (err) { preview = reason(err) }
    }
    const view = {
      mode: this.mode, title: panel.title, cwd, sections: outline(panel, this.mode),
      empty: panel.empty, canCommit: !!panel.beginCommit, notice: this.notice,
      confirm: this.commit ? this.message : undefined, selected: this.selected?.id, preview,
    }
    const signature = JSON.stringify(view)
    if (this.signature !== signature) { this.signature = signature; this.revision++ }
    return { ...view, revision: this.revision }
  }

  private async act({ action, id, message }: Request) {
    if (this.commit) {
      const submit = this.commit
      this.commit = undefined
      if (action === 'confirm') this.notice = await submit(this.message)
      this.message = ''
      return
    }
    if (action === 'changes' || action === 'openspec') {
      this.mode = action
      this.selected = undefined
    } else if (action === 'commit' && message?.trim() && this.panel?.beginCommit) {
      this.commit = await this.panel.beginCommit()
      this.message = message.trim()
    } else if (action === 'preview') {
      this.selected = this.panel?.rows.find(row => row.id === id)
    } else if (action === 'toggle') {
      const row = this.panel?.rows.find(item => item.id === id)
      if (row?.toggle) {
        this.notice = await row.toggle()
        if (this.selected === row && row.selectAfterToggle) this.selected = undefined
      }
    }
  }
}
