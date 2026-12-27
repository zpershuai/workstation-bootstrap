#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

log "Linking dotfiles"

safe_link "${ROOT_DIR}/config/shell/profile" "${HOME}/.profile"
safe_link "${ROOT_DIR}/config/git/gitconfig" "${HOME}/.gitconfig"
safe_link "${ROOT_DIR}/config/git/gitignore_global" "${HOME}/.gitignore_global"

ensure_dir "${HOME}/.config/git"
safe_link "${ROOT_DIR}/config/git/gitconfig.base" "${HOME}/.config/git/.gitconfig.base"

ensure_dir "${HOME}/.config"
safe_link "${ROOT_DIR}/config/fish" "${HOME}/.config/fish"
safe_link "${ROOT_DIR}/config/eza/theme.yml" "${HOME}/.config/eza/theme.yml"
safe_link "${ROOT_DIR}/config/ghostty" "${HOME}/.config/ghostty"
if [[ "${WITH_HERDR:-0}" == "1" ]]; then
  safe_link "${ROOT_DIR}/config/herdr/config.toml" "${HOME}/.config/herdr/config.toml"
fi
if [[ "${WITH_REX:-1}" == "1" ]]; then
  run_module "${ROOT_DIR}/scripts/mac/31_rex.sh"
fi
safe_link "${ROOT_DIR}/config/starship.toml" "${HOME}/.config/starship.toml"
safe_link "${ROOT_DIR}/config/karabiner" "${HOME}/.config/karabiner"
safe_link "${ROOT_DIR}/config/lazygit" "${HOME}/.config/lazygit"
if command -v yazi >/dev/null 2>&1; then
  safe_link "${ROOT_DIR}/config/yazi" "${HOME}/.config/yazi"
fi

safe_link "${HOME}/.dotfiles.d/repos/nvim" "${HOME}/.config/nvim"
safe_link "${HOME}/.dotfiles.d/repos/tmux" "${HOME}/.tmux"
if [[ "${WITH_CLAUDE:-0}" == "1" ]]; then
  safe_link "${HOME}/.dotfiles.d/repos/claudecode_dotfiles" "${HOME}/.claude"
fi

# TPM (Tmux Plugin Manager)
ensure_dir "${HOME}/.tmux/plugins"
safe_link "${HOME}/.dotfiles.d/repos/tpm" "${HOME}/.tmux/plugins/tpm"

safe_link "${ROOT_DIR}/misc/dotfiles" "${HOME}/.dotfiles"

TMUX_INSTALL="${HOME}/.tmux/install.sh"
if [[ -x "${TMUX_INSTALL}" ]]; then
  if is_dry_run; then
    log "DRY_RUN: would run ${TMUX_INSTALL}"
  else
    log "Running tmux install script"
    bash "${TMUX_INSTALL}"
  fi
fi

safe_link "${ROOT_DIR}/config/tmux/tmux.conf" "${HOME}/.tmux.conf"
