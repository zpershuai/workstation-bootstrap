import { spawn } from 'node:child_process'
import { createConnection, createServer } from 'node:net'
import { createInterface } from 'node:readline'
import { join } from 'node:path'
import { tmpdir } from 'node:os'
import { lstat, mkdir, unlink } from 'node:fs/promises'
import { run, reason } from './core.mts'
import { Inspector, type Mode, type Request } from './outline.mts'

const [binary, rex, mode, session, host] = process.argv.slice(2)
type Target = { mode: Mode, session: string, host: string }
const target = { mode, session, host } as Target
const dir = join(tmpdir(), 'rex-inspector-' + process.getuid!())
await mkdir(dir, { recursive: true, mode: 0o700 })
const stat = await lstat(dir)
if (!stat.isDirectory() || stat.uid !== process.getuid!() || (stat.mode & 0o077)) throw Error('Unsafe inspector directory')
const address = join(dir, 'control.sock')

// One panel per login. The socket only carries the shortcut and Rex identifiers.
async function connect() {
  return new Promise<boolean>((resolve, reject) => {
    const socket = createConnection(address)
    socket.once('connect', () => socket.end(JSON.stringify(target), () => resolve(true)))
    socket.once('error', (err: NodeJS.ErrnoException) => {
      if (err.code === 'ENOENT' || err.code === 'ECONNREFUSED') resolve(false)
      else reject(err)
    })
  })
}

async function start() {
  if (await connect()) return
  if ((await lstat(address).catch(() => null))?.isSocket()) await unlink(address)
  const server = createServer(socket => {
    let data = ''
    socket.setEncoding('utf8').on('data', part => { data += part })
    socket.once('end', () => {
      let next: Target
      try { next = JSON.parse(data) } catch { return }
      if (next?.mode !== 'changes' && next?.mode !== 'openspec') return
      if (!/^session:[a-f0-9-]+$/.test(next.session) || !/^[a-f0-9-]+$/.test(next.host)) return
      enqueue(async () => {
        if (next.session === target.session && next.mode === inspector.mode) return close()
        Object.assign(target, next)
        const revision = inspector.revision
        inspector = new Inspector(next.mode)
        inspector.revision = revision
        await refresh()
      })
    })
  })
  server.listen(address)
  const ui = spawn(binary, [], { stdio: ['pipe', 'pipe', 'inherit'] })
  let closing = false
  function close() {
    if (closing) return
    closing = true
    clearInterval(timer)
    server.close()
    ui.stdin.end()
  }
  ui.once('exit', close)
  ui.once('error', close)
  ui.stdin.on('error', close)
  process.once('SIGTERM', close)
  process.once('SIGHUP', close)
  let inspector = new Inspector(target.mode)
  let previous = ''
  let busy = 0
  let paused = false
  let chain = Promise.resolve()
  function enqueue(job: () => Promise<void>) {
    busy++
    chain = chain.then(job).catch(err => {
      previous = ''
      ui.stdin.write(JSON.stringify({ error: reason(err) }) + '\n')
    }).finally(() => { busy-- })
  }
  async function refresh(request?: Request) {
    const cwd = (await run('/', rex, ['--autostart=false','do','-s',target.session,
      join(import.meta.dirname, 'native-context.lua'), 'host=' + target.host, '--json'])).trim()
    const path = JSON.parse(cwd)
    if (!path) throw Error('Select a local terminal in Rex')
    const snapshot = JSON.stringify(await inspector.update(path, request))
    if (snapshot !== previous || request) ui.stdin.write(snapshot + '\n')
    previous = snapshot
  }
  createInterface({ input: ui.stdout }).on('line', line => {
    enqueue(async () => {
      const request = JSON.parse(line)
      if (request.action === 'pause') { paused = true; return }
      if (request.action === 'resume') { paused = false; return refresh() }
      await refresh(request)
    })
  })
  enqueue(() => refresh())
  const timer = setInterval(() => { if (!busy && !paused) enqueue(() => refresh()) }, 1500)
}

await start()
