import { execFile } from 'node:child_process'
import { promisify } from 'node:util'

const execute = promisify(execFile)

export async function run(cwd: string, command: string, args: string[], timeout = 5000) {
  const { stdout } = await execute(command, args, {
    cwd, timeout, maxBuffer: 4 * 1024 * 1024, encoding: 'utf8',
    env: { ...process.env, GIT_OPTIONAL_LOCKS: '0', GIT_TERMINAL_PROMPT: '0' },
  })
  return stdout
}

export type Row = {
  id: string
  group?: string
  text: string
  color?: number
  title?: string
  // Keep the native outline independent of the terminal's glyphs and spacing.
  outline?: { label: string, status?: string, done?: number, total?: number }
  preview?: () => Promise<string>
  selectAfterToggle?: string
  toggle?: () => Promise<string>
}

export type Panel = {
  title: string
  summary: string
  rows: Row[]
  initialId?: string
  empty: string
  hints: string
  beginCommit?: () => Promise<(message: string) => Promise<string>>
  commands?: (row: Row) => Record<string, string>
}

export type Plugin = {
  id: string
  title: string
  load: (cwd: string) => Promise<Panel>
}

export function reason(error: any) {
  return String(error.stderr || error.message || error).trim().split('\n')[0]
}
