#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

log() { printf '[check] %s\n' "$*"; }
warn() { printf '[warn] %s\n' "$*"; }
err() { printf '[error] %s\n' "$*"; }

errors=0

expect_link() {
  local src="$1"
  local dest="$2"
  if [[ ! -L "${dest}" ]]; then
    err "Missing symlink: ${dest}"
    errors=$((errors + 1))
    return 0
  fi
  local target
  target="$(readlink "${dest}")"
  if [[ "${target}" != "${src}" ]]; then
    err "Link mismatch: ${dest} -> ${target} (expected ${src})"
    errors=$((errors + 1))
  else
    log "OK: ${dest} -> ${src}"
  fi
}

log "Checking dotfile links"
expect_link "${HOME}/.dotfiles.d/repos/nvim" "${HOME}/.config/nvim"
expect_link "${HOME}/.dotfiles.d/repos/tmux" "${HOME}/.tmux"
if [[ "${WITH_CLAUDE:-0}" == "1" ]]; then
  expect_link "${HOME}/.dotfiles.d/repos/claudecode_dotfiles" "${HOME}/.claude"
fi
expect_link "${ROOT_DIR}/misc/dotfiles" "${HOME}/.dotfiles"
expect_link "${ROOT_DIR}/config/fish" "${HOME}/.config/fish"
expect_link "${ROOT_DIR}/config/eza/theme.yml" "${HOME}/.config/eza/theme.yml"
expect_link "${ROOT_DIR}/config/ghostty" "${HOME}/.config/ghostty"
if [[ "${WITH_HERDR:-0}" == "1" ]]; then
  expect_link "${ROOT_DIR}/config/herdr/config.toml" "${HOME}/.config/herdr/config.toml"
fi
if [[ "${WITH_REX:-1}" == "1" ]]; then
  rex_dir="${XDG_CONFIG_HOME:-${HOME}/.config}/rex"
  expect_link "${ROOT_DIR}/config/rex/init.lua" "${rex_dir}/init.lua"
  expect_link "${ROOT_DIR}/config/rex/workstation" "${rex_dir}/workstation"
  expect_link "${ROOT_DIR}/config/rex/rex_sidebar_block.lua" "${rex_dir}/rex_sidebar_block.lua"
  sidebar="${HOME}/.local/share/rex/workstation/rex-sidebar"
  if [[ ! -x "${sidebar}/workspace/rex-workspace-panel" ]]; then
    warn "Missing Rex Sidebar. Run bash scripts/mac/37_rex_sidebar.sh"
  elif ! grep -q "$(shasum -a 256 "${ROOT_DIR}/config/rex/workstation/rex-sidebar.patch" | cut -d' ' -f1)" \
      "${sidebar}/.workstation-build" 2>/dev/null; then
    warn "Rex Sidebar is older than its patch. Run bash scripts/mac/37_rex_sidebar.sh"
  fi
fi
expect_link "${ROOT_DIR}/config/starship.toml" "${HOME}/.config/starship.toml"
if command -v yazi >/dev/null 2>&1; then
  expect_link "${ROOT_DIR}/config/yazi" "${HOME}/.config/yazi"
fi

expect_link "${ROOT_DIR}/config/shell/profile" "${HOME}/.profile"
expect_link "${ROOT_DIR}/config/tmux/tmux.conf" "${HOME}/.tmux.conf"
expect_link "${ROOT_DIR}/config/git/gitconfig" "${HOME}/.gitconfig"
expect_link "${ROOT_DIR}/config/git/gitconfig.base" "${HOME}/.config/git/.gitconfig.base"

log "Checking shell runtime"
if eza --icons=always -d "${ROOT_DIR}" >/dev/null 2>&1; then
  log "OK: eza supports file icons"
else
  warn "Cannot display file icons with eza. Check your installation with brew info eza."
fi

if [[ "${WITH_HERDR:-0}" == "1" ]]; then
  if ! command -v herdr >/dev/null 2>&1 && [[ ! -x "${HOME}/.local/bin/herdr" ]]; then
    warn "Missing Herdr CLI. Run WITH_HERDR=1 bash scripts/mac/15_terminal.sh"
  fi
  if [[ "$(uname -m)" == "arm64" && ! -d "/Applications/Herdr.app" && ! -d "${HOME}/Applications/Herdr.app" ]] &&
    ! command -v herdr-app >/dev/null 2>&1; then
    warn "Missing Herdr Desktop. Run WITH_HERDR=1 bash scripts/mac/15_terminal.sh"
  fi
fi
expect_fish_binding() {
  local key="$1" expected="$2"
  if grep -Fxq -- "${expected}" <<<"${fish_bindings}"; then
    log "OK: fish ${key} binding"
  else
    err "fish ${key} binding mismatch"
    errors=$((errors + 1))
  fi
}

if command -v fish >/dev/null 2>&1; then
  # Use the linked startup config once and let Fish report startup errors.
  if fish_bindings="$(fish -c 'bind ctrl-c; bind -M insert ctrl-a; bind -M insert ctrl-e')"; then
    expect_fish_binding ctrl-c "bind ctrl-c 'commandline \"\"; echo \"\"; commandline -f repaint'"
    expect_fish_binding ctrl-a "bind -M insert ctrl-a beginning-of-line"
    expect_fish_binding ctrl-e "bind -M insert ctrl-e end-of-line"
  else
    err "Failed to read fish bindings"
    errors=$((errors + 1))
  fi
else
  warn "Missing fish in PATH"
fi

if command -v starship >/dev/null 2>&1; then
  log "OK: starship present"
else
  warn "Missing starship in PATH"
fi

if [[ "${SHELL:-}" != *"fish" ]]; then
  warn "Login shell is not fish; run 'chsh -s $(command -v fish)' after install if you want fish as default"
fi

log "Checking fonts"
if [[ -f "${HOME}/Library/Fonts/SauceCodeProNerdFontCompleteNerdFontNerdFont-Regular.ttf" ]]; then
  log "OK: SauceCodePro Nerd Font installed"
else
  warn "Missing font in ~/Library/Fonts"
fi

log "Checking external repos"
repos=(nvim tmux tpm)
if [[ "${WITH_CLAUDE:-0}" == "1" ]]; then
  repos+=(claudecode_dotfiles)
fi
for repo in "${repos[@]}"; do
  if [[ -d "${HOME}/.dotfiles.d/repos/${repo}/.git" ]]; then
    log "OK: repo ${repo} present"
  else
    warn "Missing repo: ${HOME}/.dotfiles.d/repos/${repo}"
  fi
done

if [[ ${errors} -gt 0 ]]; then
  err "Health check failed with ${errors} error(s)"
  exit 1
fi

log "Environment looks good"
