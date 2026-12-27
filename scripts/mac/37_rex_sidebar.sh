#!/usr/bin/env bash
set -euo pipefail

# Build HanryYu/rex-sidebar with the workstation OpenSpec patch. The upstream
# installer is not used: it rewrites init.lua, which is a link into this repo.
# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

DATA="${HOME}/.local/share/rex/workstation"
PREFIX="${DATA}/rex-sidebar"
REV=5a131a48fc8c8fa46a3127a44341dfb9880dcfb4 # rex-sidebar main, 2026-12-25
PATCH="${ROOT_DIR}/config/rex/workstation/rex-sidebar.patch"
MODE="${1:-install}"
[[ "${MODE}" == "install" || "${MODE}" == "--test" ]] || die "Usage: bash $0 [--test]"
if is_dry_run; then
  if [[ "${MODE}" == "--test" ]]; then
    log "DRY_RUN: would test Rex Sidebar ${REV:0:7} in a temporary directory"
  else
    log "DRY_RUN: would build Rex Sidebar ${REV:0:7} with OpenSpec in ${PREFIX}"
  fi
  exit 0
fi
[[ -f "${PATCH}" ]] || die "Missing Rex Sidebar patch: ${PATCH}"
need_cmd git
need_cmd cargo
need_cmd python3
python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))' || die "Rex Sidebar needs Python 3.9 or newer"

prepare_source() {
  local src="${STAGE}/src"
  git init --quiet "${src}"
  git -C "${src}" fetch --quiet --depth 1 https://github.com/HanryYu/rex-sidebar.git "${REV}"
  git -C "${src}" switch --quiet --detach FETCH_HEAD
  git -C "${src}" apply --whitespace=error "${PATCH}"
}

if [[ "${MODE}" == "--test" ]]; then
  need_cmd lua
  need_cmd rex
  STAGE="$(mktemp -d)"
  trap 'rm -rf "${STAGE}"' EXIT
  prepare_source
  (
    cd "${STAGE}/src"
    python3 -B -m unittest discover -s tests
    cargo test --locked --manifest-path workspace/native-panel/Cargo.toml
    for file in tests/test_{block,path_links,restore,ui}.lua; do
      lua "${file}"
    done
    # The controller suite uses the real Rex JSON codec with a mock session.
    rex --autostart=false do "${PWD}/tests/test_controller.lua"
  )
  log "Rex Sidebar checks passed"
  exit 0
fi

STAMP="${REV} $(python3 -c 'import hashlib, pathlib, sys; print(hashlib.sha256(pathlib.Path(sys.argv[1]).read_bytes()).hexdigest())' "${PATCH}")"
MODULE="${PREFIX}/workspace"
ensure_dir "${DATA}"
[[ ! -L "${PREFIX}" ]] || die "Expected a directory at ${PREFIX}, not a link"
mkdir -p -m 700 "${PREFIX}"

seed_preferences() {
  # Open manually by default. Preserve any later choices in Sidebar Settings.
  [[ -e "${PREFIX}/state/preferences.json" ]] && return
  python3 -B - "${MODULE}" "${PREFIX}/state" <<'PY'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import worker
prefs = dict(worker.DEFAULT_PREFERENCES, autoShow=[], entries=["changes", "commit", "openspec"], uiMode="tui")
worker.atomic_json(Path(sys.argv[2]), worker.PREFERENCES_NAME, prefs)
PY
  log "Rex Sidebar opens manually. Configure Auto-show for agents in Sidebar Settings."
}

retire_legacy_panel() {
  # The previous SwiftUI helper used this name. The new sidebar has no launcher here.
  local legacy="${DATA}/bin/rex-sidebar"
  if [[ -f "${legacy}" && ! -L "${legacy}" ]] && file -b "${legacy}" | grep -q Mach-O; then
    pkill -f "${legacy}" 2>/dev/null || true
    backup_path "${legacy}"
  fi
}

for dir in state sources; do mkdir -p -m 700 "${PREFIX}/${dir}"; done
if [[ -f "${PREFIX}/.workstation-build" && "$(cat "${PREFIX}/.workstation-build")" == "${STAMP}" &&
      -x "${MODULE}/rex-workspace-panel" ]]; then
  seed_preferences
  retire_legacy_panel
  log "Rex Sidebar is current"
  exit 0
fi

STAGE="$(mktemp -d "${DATA}/.rex-sidebar.XXXXXX")"
trap 'rm -rf "${STAGE}"' EXIT
SRC="${STAGE}/src"
prepare_source
cargo build --release --locked --manifest-path "${SRC}/workspace/native-panel/Cargo.toml" \
  --target-dir "${STAGE}/target"

OUT="${STAGE}/workspace"
mkdir -m 700 "${OUT}" "${OUT}/lua" "${OUT}/LICENSES"
install -m 600 "${SRC}"/workspace/*.py "${OUT}/"
install -m 600 "${SRC}"/workspace/lua/*.lua "${OUT}/lua/"
install -m 600 "${SRC}/LICENSE" "${SRC}/NOTICE.md" "${OUT}/"
install -m 600 "${SRC}/LICENSES/Unicode-3.0.txt" "${OUT}/LICENSES/"
install -m 700 "${STAGE}/target/release/rex-workspace-panel" "${OUT}/rex-workspace-panel"
printf '#!/bin/sh\nexec %q "$@"\n' "${MODULE}/rex-workspace-panel" > "${OUT}/tui-entry"
chmod 700 "${OUT}/tui-entry"

# The watcher holds the old module open. It restarts on the next Toggle Sidebar.
if [[ -f "${MODULE}/worker.py" ]]; then
  python3 -B "${MODULE}/worker.py" stop --module "${MODULE}" --state-dir "${PREFIX}/state" >/dev/null 2>&1 || true
  backup_path "${MODULE}"
fi
if ! mv "${OUT}" "${MODULE}"; then
  if [[ -d "${BACKUP_DIR}/workspace" ]]; then
    mv "${BACKUP_DIR}/workspace" "${MODULE}"
  fi
  die "Failed to install Rex Sidebar"
fi
printf '%s\n' "${STAMP}" > "${PREFIX}/.workstation-build"
seed_preferences
retire_legacy_panel
log "Installed Rex Sidebar ${REV:0:7} with OpenSpec in ${PREFIX}"

REX_BIN="$(command -v rex || true)"
if [[ -n "${REX_BIN}" ]] && "${REX_BIN}" --autostart=false config reload >/dev/null 2>&1; then
  log "Rex reloaded. Focus an agent or shell pane and press Ctrl+Q then g."
else
  log "Run rex config reload, then press Ctrl+Q then g in an agent pane."
fi
