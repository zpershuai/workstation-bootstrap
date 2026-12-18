#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

SRC="${ROOT_DIR}/config/rex/workstation/rex-sidebar"
BIN="${HOME}/.local/share/rex/workstation/bin"
if is_dry_run; then
  log "DRY_RUN: would build the native Rex panel in ${BIN}"
  exit 0
fi
need_cmd swiftc
need_cmd node
node -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 24 ? 0 : 1)' ||
  die "Rex sidebar needs Node 24 or newer"
ensure_dir "${BIN}"
DEST="${BIN}/rex-sidebar"
if [[ -x "${DEST}" && "${DEST}" -nt "${SRC}/Inspector.swift" && "${DEST}" -nt "${SRC}/main.swift" ]]; then
  log "Native Rex sidebar is current"
  exit 0
fi
STAGE="$(mktemp -d "${BIN}/.sidebar.XXXXXX")"
trap 'rm -r "${STAGE}"' EXIT
swiftc "${SRC}/Inspector.swift" "${SRC}/main.swift" -o "${STAGE}/rex-sidebar"
if [[ -e "${DEST}" || -L "${DEST}" ]]; then
  backup_path "${DEST}"
fi
mv "${STAGE}/rex-sidebar" "${DEST}"
log "Installed ${DEST}"
