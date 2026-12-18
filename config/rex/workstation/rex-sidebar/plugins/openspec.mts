import { basename, dirname, join } from 'node:path'
import { lstat, readdir, readFile, rename, unlink, writeFile } from 'node:fs/promises'
import { randomUUID } from 'node:crypto'
import type { Plugin, Row } from '../core.mts'

async function stat(path: string) {
  try { return await lstat(path) }
  catch (err: any) { if (err.code !== 'ENOENT') throw err }
}

async function directories(root: string) {
  if (!(await stat(root))?.isDirectory()) return []
  return (await readdir(root, { withFileTypes: true }))
    .filter(item => item.isDirectory() && !item.name.startsWith('.')).map(item => item.name).sort()
}

async function workspace(cwd: string) {
  for (let dir = cwd; ; dir = dirname(dir)) {
    if ((await stat(join(dir, 'openspec')))?.isDirectory()) return dir
    if (dir === dirname(dir)) throw Error('No openspec/ in this folder or its parents')
  }
}

export function parseTasks(source: string) {
  const items = []
  let fence = ''
  for (const line of source.matchAll(/^.*$/gm)) {
    const marker = line[0].match(/^\s*(`{3,}|~{3,})/)?.[1]
    if (marker) {
      if (!fence) fence = marker
      else if (marker.startsWith(fence)) fence = ''
      continue
    }
    if (fence) continue
    const task = line[0].match(/^(\s*[-*+]\s+\[)([ xX])\]\s+(.*)$/)
    if (task) items.push({ offset: line.index + task[1].length, done: task[2] !== ' ', text: task[3] })
  }
  return items
}

async function document(path: string) {
  const info = await stat(path)
  if (!info?.isFile() || info.size > 2 * 1024 * 1024) throw Error('Expected a regular document under 2 MiB')
  return readFile(path, 'utf8')
}

async function toggleTask(path: string, source: string, offset: number) {
  const info = await lstat(path)
  const tmp = join(dirname(path), '.tasks-' + randomUUID())
  const next = source.slice(0, offset) + (source[offset] === ' ' ? 'x' : ' ') + source.slice(offset + 1)
  await writeFile(tmp, next, { flag: 'wx', mode: info.mode })
  try {
    if (!(await lstat(dirname(path))).isDirectory() || await document(path) !== source)
      throw Error('tasks.md changed. Review and retry.')
    await rename(tmp, path)
  } finally {
    await unlink(tmp).catch(() => {})
  }
  return source[offset] === ' ' ? 'Task completed' : 'Task reopened'
}

export const openspec: Plugin = {
  id: 'openspec', title: 'OpenSpec',
  async load(cwd) {
    const root = await workspace(cwd)
    const changes = join(root, 'openspec', 'changes')
    const names = (await directories(changes)).filter(name => name !== 'archive')
    const rows: Row[] = []
    let done = 0, total = 0
    for (const name of names) {
      const dir = join(changes, name)
      const path = join(dir, 'tasks.md')
      const source = (await stat(path))?.isFile() ? await document(path) : ''
      const tasks = parseTasks(source)
      const count = tasks.filter(task => task.done).length
      done += count
      total += tasks.length
      const progress = Math.round(count * 8 / (tasks.length || 1))
      const bar = '━'.repeat(progress) + '─'.repeat(8 - progress)
      const docs = ['proposal.md', 'design.md', 'tasks.md']
      for (const spec of await directories(join(dir, 'specs'))) docs.push('specs/' + spec + '/spec.md')
      const group: Row[] = []
      for (const doc of docs) {
        const file = join(dir, doc)
        if ((await stat(file))?.isFile()) group.push({
          id: name + '/' + doc, text: '  ▤ ' + doc, title: doc, color: 110,
          outline: { label: doc },
          preview: () => document(file),
        })
      }
      group.unshift({
        id: name, title: name, color: count === tasks.length && tasks.length ? 114 : 80,
        outline: { label: name, done: count, total: tasks.length },
        text: '▾ ' + (tasks.length ? bar + ' ' + count + '/' + tasks.length : 'Draft') + '  ' + name,
        preview: group[0]?.preview ?? (async () => 'No documents yet'),
      })
      for (const task of tasks) group.push({
        id: name + ':task:' + task.offset, title: name,
        outline: { label: task.text, status: task.done ? 'done' : 'todo' },
        text: '  ' + (task.done ? '✓ ' : '○ ') + task.text, color: task.done ? 108 : 252,
        preview: async () => task.text,
        toggle: () => toggleTask(path, source, task.offset),
      })
      for (const row of group) {
        row.group = name
        rows.push(row)
      }
    }
    return {
      title: basename(root), summary: names.length + (names.length === 1 ? ' change' : ' changes') + '   ✓ ' + done + '/' + total + ' tasks',
      rows, empty: 'No active changes', hints: 'Space task  a/v/x copy agent cmd',
      commands(row): Record<string, string> {
        const name = row.group
        if (!name || !/^[a-z0-9][a-z0-9_-]*$/i.test(name)) return {}
        return { a: '/opsx:apply ' + name, v: '/opsx:verify ' + name, x: '/opsx:archive ' + name }
      },
    }
  },
}
