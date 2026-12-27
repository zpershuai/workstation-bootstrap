#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

CONFIG_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/rex"
REX_BIN="$(command -v rex || true)"
if [[ -z "${REX_BIN}" ]]; then
  for app_dir in /Applications "${HOME}/Applications"; do
    candidate="${app_dir}/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
    if [[ -x "${candidate}" ]]; then
      REX_BIN="${candidate}"
      break
    fi
  done
fi

case "${1:-}" in
  ""|--apply|--plugins|--tracker) ;;
  *) die "Usage: bash scripts/mac/31_rex.sh [--apply|--plugins|--tracker]" ;;
esac
if [[ -n "${1:-}" ]]; then
  [[ -x "${REX_BIN}" ]] || die "Install Rex.app first"
  need_cmd jq
  [[ "${REX_CONFIG:-${CONFIG_DIR}/init.lua}" == "${CONFIG_DIR}/init.lua" ]] ||
    die "REX_CONFIG overrides the managed init.lua"
  if ! is_dry_run; then
    "${REX_BIN}" --autostart=false whoami --json >/dev/null || die "Open Rex first"
  fi
fi

if [[ -x "${REX_BIN}" ]] && ! is_dry_run; then
  "${REX_BIN}" config check "${ROOT_DIR}/config/rex/init.lua" >/dev/null ||
    die "Rex configuration failed validation"
fi
safe_link "${ROOT_DIR}/config/rex/workstation" "${CONFIG_DIR}/workstation"
safe_link "${ROOT_DIR}/config/rex/init.lua" "${CONFIG_DIR}/init.lua"
safe_link "${ROOT_DIR}/config/rex/rex_sidebar_block.lua" "${CONFIG_DIR}/rex_sidebar_block.lua"

if [[ -n "${1:-}" ]]; then
  if [[ "$1" == "--plugins" || "$1" == "--tracker" ]]; then
    run_or_preview bash "${ROOT_DIR}/scripts/mac/32_rex_plugins.sh" "$1"
  fi
  if is_dry_run; then
    log "DRY_RUN: would validate and reload Rex"
    exit 0
  fi
  "${REX_BIN}" config check --json | jq -e 'any(.actions[]; .name == "ws_browser")' >/dev/null ||
    die "Rex did not find the workstation actions"
  "${REX_BIN}" --autostart=false config reload
  "${REX_BIN}" --autostart=false actions --json |
    jq -e 'any(.actions[]; .name == "ws_browser")' >/dev/null ||
    die "The server is using a different config. Check REX_CONFIG."
  if [[ "$1" == "--plugins" ]]; then
    "${REX_BIN}" --autostart=false do amber op=info --json |
      jq -e --arg dir "${HOME}/.local/share/rex/workstation/plugins" '.root == $dir' >/dev/null ||
      die "The running server did not load the workstation Amber configuration"
    "${HOME}/.local/share/rex/workstation/amber/bin/amber" --plain restore
    "${REX_BIN}" --autostart=false actions --json |
      jq -e 'any(.actions[]; .name == "leaf_browser")' >/dev/null ||
      die "Rex plugins failed to load"
  fi
  log "Rex configuration loaded"
  if [[ "$1" != "--tracker" ]]; then
    client_id="$("${REX_BIN}" --autostart=false client ls --json | jq -r '
      [.clients[] | select(.info.kind == "app" and .info.platform == "macos"
        and .connection_state == "connected")] | if length == 1 then .[0].client_id else empty end')"
    # A local config reload works even when the app declines remote UI actions.
    if [[ -n "${client_id}" ]] &&
      ! output="$("${REX_BIN}" --autostart=false -C "${client_id}" do ws_appearance 2>&1)"; then
      log "Appearance was not applied automatically. ${output}"
      client_id=""
    fi
    if [[ -z "${client_id}" ]]; then
      log "In Rex press Cmd+Shift+P and choose Apply Herdr font and dark appearance."
    fi
  fi
fi
