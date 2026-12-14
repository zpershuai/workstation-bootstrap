#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

log() {
  printf '[backup] %s\n' "$*"
}

BACKUP_DIR="${HOME}/.dotfiles_backup/$(date +%Y%m%d-%H%M%S)"
log "Backup dir: ${BACKUP_DIR}"
if [[ "${DRY_RUN:-0}" != "1" ]]; then
  mkdir -p "${BACKUP_DIR}"
fi

paths=(
  "${HOME}/.profile"
  "${HOME}/.tmux.conf"
  "${HOME}/.gitconfig"
  "${HOME}/.config/git/.gitconfig.base"
  "${HOME}/.config/fish"
  "${HOME}/.config/ghostty"
  "${HOME}/.config/karabiner"
  "${HOME}/.config/nvim"
  "${HOME}/.tmux"
  "${HOME}/.dotfiles"
)

for p in "${paths[@]}"; do
  if [[ -e "${p}" || -L "${p}" ]]; then
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
      log "DRY_RUN: would move ${p} to ${BACKUP_DIR}"
      continue
    fi
    log "Moving ${p} -> ${BACKUP_DIR}"
    mv "${p}" "${BACKUP_DIR}/"
  else
    log "Skip missing ${p}"
  fi
done

log "Done."
