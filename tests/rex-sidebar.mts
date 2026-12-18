import test, { type TestContext } from 'node:test'
import assert from 'node:assert/strict'
import { mkdtemp, mkdir, writeFile, readFile, rm, symlink } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { changes } from '../config/rex/workstation/rex-sidebar/plugins/changes.mts'
import { openspec } from '../config/rex/workstation/rex-sidebar/plugins/openspec.mts'
import { run, type Panel } from '../config/rex/workstation/rex-sidebar/core.mts'
import { wrap } from '../config/rex/workstation/rex-sidebar/screen.mts'
import { Inspector } from '../config/rex/workstation/rex-sidebar/outline.mts'

async function fixture(t: TestContext) {
  const root = await mkdtemp(join(tmpdir(), 'sidebar test-'))
  t.after(() => rm(root, { recursive: true, force: true }))
  const git = (...args: string[]) => run(root, 'git', args)
  await git('init', '-q')
  await git('config', 'user.email', 'test@example.invalid')
  await git('config', 'user.name', 'Sidebar Test')
  await git('config', 'core.hooksPath', '/dev/null')
  await git('config', 'commit.gpgsign', 'false')
  return { root, git }
}
function row(panel: Panel, id: string) {
  const found = panel.rows.find(item => item.id === id)
  assert.ok(found, id)
  return found
}

test('stage literal paths, unstage before first commit and review both sides of a partial stage', async t => {
  const { root, git } = await fixture(t)
  const path = ':(glob)*.txt'
  const file = join(root, path)
  await writeFile(file, 'first\n')
  await writeFile(join(root, 'other.txt'), 'other')
  const original = row(await changes.load(root), 'work:' + path)
  assert.match(await original.preview!(), /first/)
  await original.toggle!()
  assert.equal(await git('diff', '--cached', '--name-only'), path + '\n')
  await assert.rejects(original.toggle!(), /status changed/)
  await row(await changes.load(root), 'index:' + path).toggle!()
  assert.equal(await git('diff', '--cached', '--name-only'), '')
  await original.toggle!()
  const submit = await (await changes.load(root)).beginCommit!()
  await submit('initial')
  await writeFile(file, 'second\n')
  await row(await changes.load(root), 'work:' + path).toggle!()
  await writeFile(file, 'third\n')
  const panel = await changes.load(root)
  assert.match(await row(panel, 'index:' + path).preview!(), /\+second/)
  assert.match(await row(panel, 'work:' + path).preview!(), /\+third/)
  const pending = await panel.beginCommit!()
  await git('add', 'other.txt')
  await assert.rejects(pending('stale'), /Index or HEAD changed/)
  assert.equal(await git('log', '-1', '--format=%s'), 'initial\n')
})

test('follow the nearest workspace, read spec deltas and preserve Markdown when checking a task', async t => {
  const { root } = await fixture(t)
  const dir = join(root, 'openspec/changes/feature')
  const path = join(dir, 'tasks.md')
  await mkdir(join(dir, 'specs/core'), { recursive: true })
  await mkdir(join(root, 'openspec/changes/archive/old'), { recursive: true })
  await mkdir(join(root, 'src'))
  await writeFile(join(dir, 'specs/core/spec.md'), '# Delta')
  const source = '~~~\r\n- [ ] example\r\n~~~\r\n- [X] Ready\r\n  - [ ] 任务\r\n'
  await writeFile(path, source)
  const panel = await openspec.load(join(root, 'src'))
  assert.match(panel.summary, /1 change .*1\/2 tasks/)
  assert.equal(await row(panel, 'feature/specs/core/spec.md').preview!(), '# Delta')
  const task = panel.rows.at(-1)!
  assert.equal(panel.commands!(task).a, '/opsx:apply feature')
  await task.toggle!()
  assert.equal(await readFile(path, 'utf8'), source.replace('[ ] 任务', '[x] 任务'))
  await writeFile(path, 'Someone else edited this file')
  await assert.rejects(task.toggle!(), /changed/)
  assert.equal(await readFile(path, 'utf8'), 'Someone else edited this file')
  await rm(path)
  await symlink('specs/core/spec.md', path)
  assert.ok(!(await openspec.load(root)).rows.some(item => item.toggle))
})

test('no terminal control sequences from previews, wrap wide characters', () => {
  const lines = wrap('中文ab\x1b[2J', 4)
  assert.equal(lines[0].text, '中文')
  assert.ok(lines.every(line => !line.text.includes('\x1b')))
})

test('native Git groups, preview, stale controls and two-step commit', async t => {
  const { root, git } = await fixture(t)
  const ui = new Inspector('changes')
  await writeFile(join(root, 'file.txt'), 'one')
  const first = await ui.update(root)
  assert.deepEqual(first.sections.map(s => s.name), ['Untracked'])
  const staged = await ui.update(root, { action: 'toggle', revision: first.revision, id: 'work:file.txt' })
  assert.equal(staged.canCommit, true)
  await writeFile(join(root, 'file.txt'), 'two')
  const both = await ui.update(root)
  assert.deepEqual(both.sections.map(s => s.name), ['Staged', 'Changes'])
  const stale = await ui.update(root, { action: 'toggle', revision: staged.revision, id: 'work:file.txt' })
  assert.match(stale.notice, /changed/)
  assert.equal(await git('show', ':file.txt'), 'one')
  const diff = await ui.update(root, { action: 'preview', revision: stale.revision, id: 'work:file.txt' })
  assert.match(diff.preview!, /\+two/)
  const ask = await ui.update(root, { action: 'commit', revision: diff.revision, message: 'initial' })
  assert.equal(ask.confirm, 'initial')
  await assert.rejects(git('rev-parse', '--verify', 'HEAD'))
  const result = await ui.update(root, { action: 'confirm', revision: ask.revision })
  assert.equal(result.canCommit, false)
  assert.equal(await git('show', 'HEAD:file.txt'), 'one')
})

test('native inspector derives task progress and rejects cross-project writes', async t => {
  const { root } = await fixture(t)
  const dir = join(root, 'openspec/changes/feature')
  await mkdir(dir, { recursive: true })
  await writeFile(join(dir, 'tasks.md'), '- [ ] Hello')
  const ui = new Inspector('changes')
  const git = await ui.update(root)
  const spec = await ui.update(root, { action: 'openspec', revision: git.revision })
  assert.equal(spec.sections[0].commands?.v, '/opsx:verify feature')
  assert.equal(spec.sections[0].total, 1)
  const done = await ui.update(root, { action: 'toggle', revision: spec.revision, id: 'feature:task:3' })
  assert.equal(done.sections[0].done, 1)
  await ui.update(dir, { action: 'toggle', revision: done.revision, id: 'feature:task:3' })
  assert.equal(await readFile(join(dir, 'tasks.md'), 'utf8'), '- [x] Hello')
})
