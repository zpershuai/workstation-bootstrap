#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

if ! command -v npm >/dev/null 2>&1; then
  if is_dry_run || command -v brew >/dev/null 2>&1; then
    log "npm not found; installing node via Homebrew"
    run_or_preview brew install node
  else
    log "npm not found and Homebrew missing; install Node.js or Homebrew first"
    exit 0
  fi
fi

install_packages() {
  local file="$1" package
  [[ -f "${file}" ]] || die "Missing ${file}"
  while read -r package || [[ -n "${package}" ]]; do
    [[ -z "${package}" || "${package}" == \#* ]] && continue
    if [[ "${package}" == @fission-ai/openspec@* && -x "${HOME}/.local/bin/openspec" ]]; then
      log "Keeping existing ~/.local/bin/openspec"
      continue
    fi
    run_or_preview npm install -g "${package}" </dev/null
  done < "${file}"
}

install_packages "${ROOT_DIR}/npm/packages.txt"
if [[ "${WITH_CLAUDE:-0}" == "1" ]]; then
  install_packages "${ROOT_DIR}/npm/claude.txt"
fi
