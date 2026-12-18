#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

# Optional. Herdr Desktop has its own config repository, separate from the TUI.
need_cmd python3
need_cmd herdr-app
mods="${HERDR_APP_HOME:-${HOME}/.config/herdr-app}/mods"
prefix="${mods}/tmux-prefix"
browser="${mods}/tmux-browser"
src="${ROOT_DIR}/config/herdr/workstation-browser"
[[ -f "${prefix}/main.js" && -f "${prefix}/mod.json" ]] || die "Missing tmux-prefix in ${mods}"
[[ ! -L "${prefix}" && ! -L "${prefix}/main.js" ]] || die "Refusing to replace a linked prefix"
[[ ! -L "${browser}" ]] || die "Refusing to replace a linked browser mod"

stage="$(mktemp -d)"
trap 'rm -r "${stage}"' EXIT
cp -R "${prefix}" "${stage}/tmux-prefix"
cp "${stage}/tmux-prefix/main.js" "${stage}/original.js"
cp -R "${src}" "${stage}/tmux-browser"
python3 - "${stage}/tmux-prefix/main.js" <<'PY'
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_bytes().decode()
marker = 'const BINDINGS = ['
row = '  ["w", "Open browser", "mod.open", { name: "tmux-browser" }],'
if text.count(marker) != 1:
    sys.exit("Unrecognized tmux-prefix bindings")
bindings = re.findall(r"""\[\s*["']w["']\s*,""", text)
if bindings:
    if len(bindings) != 1 or row not in text.splitlines():
        sys.exit("Ctrl+Q w is already assigned")
else:
    newline = "\r\n" if "\r\n" in text else "\n"
    path.write_bytes(text.replace(marker, marker + newline + row, 1).encode())
PY

if [[ -e "${browser}" ]]; then
  for file in main.js route.js mod.json leaf-webkit.sh; do
    cmp -s "${browser}/${file}" "${src}/${file}" || die "Existing ${browser} differs. Review it before installing."
  done
fi

if is_dry_run; then
  log "DRY_RUN: checked prefix compatibility. Would validate both mods and install Ctrl+Q w in ${mods}"
  exit 0
fi

if [[ ! -e "${browser}" && ! -w "${mods}" ]]; then
  die "Cannot install tmux-browser. No write access to ${mods}"
fi
if ! cmp -s "${stage}/original.js" "${stage}/tmux-prefix/main.js" && [[ ! -w "${prefix}/main.js" ]]; then
  die "Cannot add Ctrl+Q w. No write access to ${prefix}/main.js"
fi

herdr-app check "${stage}/tmux-browser"
herdr-app check "${stage}/tmux-prefix"
if [[ ! -e "${browser}" ]]; then
  ensure_dir "${browser}"
  for file in route.js leaf-webkit.sh main.js mod.json; do
    install -m 644 "${src}/${file}" "${browser}/${file}"
  done
fi
if ! cmp -s "${stage}/original.js" "${stage}/tmux-prefix/main.js"; then
  cmp -s "${stage}/original.js" "${prefix}/main.js" || die "Prefix changed during validation"
  ensure_dir "${BACKUP_DIR}/tmux-prefix"
  cp -p "${prefix}/main.js" "${BACKUP_DIR}/tmux-prefix/main.js"
  log "Backed up prefix in ${BACKUP_DIR}/tmux-prefix"
  cp "${stage}/tmux-prefix/main.js" "${prefix}/main.js"
fi
log "Herdr Desktop browser ready. Press Ctrl+Q, then w."
