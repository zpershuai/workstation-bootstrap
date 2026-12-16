#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

DATA="${HOME}/.local/share/rex/workstation"
REV=6a690a8b2dd41e341c583a07b24936f5efdac70d # Milo v0.2.2
if is_dry_run; then
  log "DRY_RUN: would build Milo with Leaf support in ${DATA}/bin/milo-leaf"
  exit 0
fi
need_cmd git
need_cmd cargo
ensure_dir "${DATA}/bin"
[[ ! -d "${DATA}/bin/milo-leaf" ]] || die "Expected a file at ${DATA}/bin/milo-leaf, not a directory"
STAGE="$(mktemp -d "${DATA}/.milo.XXXXXX")"
trap 'rm -r "${STAGE}"' EXIT

git -C "${STAGE}" init --quiet
git -C "${STAGE}" fetch --quiet --depth 1 https://github.com/mcc0x/milo.git "${REV}"
git -C "${STAGE}" switch --quiet --detach FETCH_HEAD
git -C "${STAGE}" apply "${ROOT_DIR}/config/rex/workstation/milo-leaf.patch"
(cd "${STAGE}" && cargo build --release --locked --target-dir "${STAGE}/target")
install -m 755 "${STAGE}/target/release/milo" "${STAGE}/milo-leaf"
mv -f "${STAGE}/milo-leaf" "${DATA}/bin/milo-leaf"
log "Installed Milo with Leaf support. Quit any open Milo panel and reopen it with Ctrl+Q f."
