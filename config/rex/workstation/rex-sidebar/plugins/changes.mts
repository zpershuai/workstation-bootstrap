import { basename, dirname, join } from 'node:path'
import { lstat, readFile, readlink } from 'node:fs/promises'
import { run, type Plugin, type Row } from '../core.mts'

const git = (cwd: string, ...args: string[]) =>
  run(cwd, 'git', ['--literal-pathspecs', ...args], args[0] === 'commit' ? 120000 : 5000)

async function untracked(file: string) {
  const stat = await lstat(file)
  if (stat.isSymbolicLink()) return 'Link → ' + await readlink(file)
  if (!stat.isFile() || stat.size > 512 * 1024) return 'Directory or file larger than 512 KiB'
  const content = await readFile(file, 'utf8')
  if (content.includes('\0')) return 'Binary file'
  return content.split('\n').map(line => '+' + line).join('\n')
}

// Include both HEAD and the index so a background agent cannot silently change
// what the commit prompt refers to while the user is typing.
async function stagedState(root: string) {
  return await git(root, 'rev-parse', '--abbrev-ref', 'HEAD').catch(() => 'unborn')
    + await git(root, 'rev-parse', '--verify', 'HEAD').catch(() => '')
    + await git(root, 'diff', '--cached', '--raw', '--no-abbrev', '--no-renames', '-z')
}

export const changes: Plugin = {
  id: 'changes', title: 'Changes',
  async load(cwd) {
    const root = (await git(cwd, 'rev-parse', '--show-toplevel')).replace(/\n$/, '')
    const status = (path?: string) => git(root, 'status', '--porcelain=v1', '--no-renames',
      '--untracked-files=all', '-z', '--', ...(path ? [path] : []))
    const [raw, branch] = await Promise.all([
      status(), git(root, 'symbolic-ref', '--short', '-q', 'HEAD').catch(() => git(root, 'rev-parse', '--short', 'HEAD')),
    ])
    if (raw.includes('\ufffd')) throw Error('Unsupported path encoding. Open Lazygit.')
    const entries = raw.split('\0').filter(Boolean).map(record => ({
      record, path: record.slice(3), code: record.slice(0, 2),
    }))
    // Keep a folder together even when status interleaves subdirectories.
    entries.sort((a, b) => dirname(a.path).localeCompare(dirname(b.path)))
    const rows: Row[] = []
    let staged = 0
    // Separate rows for the two sides of a partially staged file.
    for (const cached of [true, false]) {
      let previous = ''
      for (const { record, path, code } of entries) {
        const conflict = ['DD','AU','UD','UA','DU','AA','UU'].includes(code)
        if (cached && (conflict || code === '??')) continue
        const mark = conflict ? '!' : code[cached ? 0 : 1]
        if (mark === ' ') continue
        if (cached) staged++
        const parts = path.split('/')
        const file = parts.pop()
        const dir = parts.join('/')
        const group = dir ? 'dir:' + cached + ':' + dir : undefined
        if (group && previous !== dir) {
          rows.push({ id: group, group, text: '▾ ' + dir + '/', color: 110 })
        }
        previous = dir
        rows.push({
          id: (cached ? 'index:' : 'work:') + path,
          selectAfterToggle: (cached ? 'work:' : 'index:') + path,
          group, text: (dir ? '  ' : '') + (cached ? '✓ ' : '○ ') + mark + '  ' + (file || path),
          color: cached ? 114 : mark === 'D' || conflict ? 203 : mark === '?' ? 80 : 221,
          title: (cached ? 'Staged  ' : 'Working  ') + path,
          outline: { label: path, status: mark },
          preview: async () => {
            if (code === '??') return untracked(join(root, path))
            const diff = await git(root, 'diff', '--no-ext-diff', '--no-textconv', '--no-color',
              '--no-renames', ...(cached ? ['--cached'] : []), '--', path)
            return diff.replace(/^diff --git .*\n(index .*\n)?(--- .*\n\+\+\+ .*\n)?/, '') || 'No text diff'
          },
          toggle: conflict || path.endsWith('/') ? undefined : async () => {
            if (await status(path) !== record + '\0') throw Error('File status changed. Refresh and retry.')
            if (cached) await git(root, 'reset', '-q', '--', path)
            else await git(root, 'add', '--', path)
            return (cached ? 'Unstaged ' : 'Staged ') + path
          },
        })
      }
    }
    // Directory rows are selectable too. Preview the first file in the folder.
    for (const [i, row] of rows.entries()) {
      if (row.id === row.group) row.preview = rows[i + 1]?.preview
    }
    return {
      title: basename(root) + '  ·  ' + branch.trim(),
      summary: entries.length + (entries.length === 1 ? ' file' : ' files') + '   ✓ ' + staged + ' staged',
      initialId: rows.find(row => row.id !== row.group)?.id,
      rows, empty: 'Working tree clean', hints: 'Space stage/unstage  c commit',
      beginCommit: staged ? async () => {
        const state = await stagedState(root)
        return async (message: string) => {
          if (state !== await stagedState(root)) throw Error('Index or HEAD changed. Review before committing.')
          return (await git(root, 'commit', '-m', message)).split('\n')[0]
        }
      } : undefined,
    }
  },
}
