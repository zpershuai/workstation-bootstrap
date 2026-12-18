#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

need_cmd herdr-app
need_cmd python3
mods="${HERDR_APP_HOME:-${HOME}/.config/herdr-app}/mods"
tabs="${mods}/sheet-tabs-workflow"
menu="${mods}/tmux-leaf"
src="${ROOT_DIR}/config/herdr/tmux-leaf"
[[ -f "${tabs}/main.js" && -f "${tabs}/mod.json" ]] || die "Missing sheet-tabs-workflow"
[[ -f "${mods}/tmux-browser/main.js" ]] || die "Run scripts/mac/33_herdr_browser.sh first"
[[ ! -L "${tabs}" && ! -L "${tabs}/main.js" && ! -L "${menu}" ]] || die "Refusing to replace symlinks"
if [[ -e "${menu}" ]]; then
  for file in main.js mod.json leaf.svg; do
    cmp -s "${src}/${file}" "${menu}/${file}" || die "Existing Leaf menu differs. Review ${menu}/${file} first."
  done
fi

stage="$(mktemp -d)"
trap 'rm -r "${stage}"' EXIT
cp -R "${src}" "${stage}/tmux-leaf"
cp -R "${tabs}" "${stage}/sheet-tabs-workflow"
target="${stage}/sheet-tabs-workflow/main.js"
cp "${target}" "${stage}/original.js"
python3 - "${target}" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_bytes().decode()
anchor = '        .when(panelIcons, el => el.child(panelButton("openspec", "OpenSpec", "mods/openspec/openspec.svg")))'
button = '''        .when(panelIcons, el => el.child(h_flex().id("leaf-menu-button").h(28).px(9).gap(6)
          .flex_none().items_center().rounded(7).cursor_pointer().accessibility_label("Leaf").tooltip("Leaf")
          .text_size(12.5).text_color(t.muted).hover(s => s.bg(t.hover).text_color(t.foreground))
          .on_mouse_down("left", stop).on_click(() => run("mod.open", { name: "tmux-leaf" }))
          .child(svg("mods/tmux-leaf/leaf.svg").size(14).text_color(t.done))
          .when(panelLabels, row => row.child("Leaf").child(svg("mods/workspace-chrome/chevron-down.svg").size(11)))))'''
edits = [
    ('(enabled.includes("changes") ? 86 : 0) + 86;', '(enabled.includes("changes") ? 86 : 0) + 86 + 78;'),
    ('"openspec"].includes(panel)).length * 32;', '"openspec"].includes(panel)).length * 32 + 32;'),
    (anchor, anchor + '\n' + button),
]
if 'tmux-leaf' in text or 'leaf-menu-button' in text:
    if text.count('id("leaf-menu-button")') != 1 or text.count('name: "tmux-leaf"') != 1:
        sys.exit("Existing Leaf button differs. Leaving the tab bar unchanged.")
else:
    for old, new in edits:
        if text.count(old) != 1:
            sys.exit("Unsupported tab bar. No changes made.")
        text = text.replace(old, new, 1)
    path.write_bytes(text.encode())
PY

if is_dry_run; then
  log "DRY_RUN: tab bar compatible. Would check and install Leaf next to OpenSpec."
  exit 0
fi
[[ -w "${mods}" && -w "${tabs}/main.js" ]] || die "Cannot write to ${mods}. Run this script in Terminal."
herdr-app check "${stage}/tmux-leaf"
herdr-app check "${stage}/sheet-tabs-workflow"
if [[ ! -e "${menu}" ]]; then
  ensure_dir "${menu}"
  for file in leaf.svg main.js mod.json; do
    install -m 644 "${src}/${file}" "${menu}/${file}"
  done
fi
if ! cmp -s "${target}" "${stage}/original.js"; then
  cmp -s "${tabs}/main.js" "${stage}/original.js" || die "Tab bar changed during validation"
  ensure_dir "${BACKUP_DIR}/sheet-tabs-workflow"
  cp -p "${tabs}/main.js" "${BACKUP_DIR}/sheet-tabs-workflow/main.js"
  log "Tab bar backup saved in ${BACKUP_DIR}/sheet-tabs-workflow"
  cp "${target}" "${tabs}/main.js"
fi
log "Leaf menu ready in the main-agent-ids tab bar."
