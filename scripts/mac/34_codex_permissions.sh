#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

# Opt-in only. Keep credentials, project trust, hooks and other preferences local.
config="${CODEX_HOME:-${HOME}/.codex}/config.toml"
[[ -f "${config}" && ! -L "${config}" ]] || die "Expected a regular file at ${config}"
need_cmd python3
python3 -c 'import tomllib' 2>/dev/null || die "Python 3.11+ is required"

python3 - "${config}" "${BACKUP_DIR}" "${DRY_RUN}" <<'PY'
import os
from pathlib import Path
import re
import sys
import tempfile
import tomllib

path, backup = map(Path, sys.argv[1:3])
original = path.read_bytes()
before = tomllib.loads(original.decode())
if "default_permissions" in before:
    sys.exit("A custom permissions profile is active. Leaving it unchanged.")

settings = {
    "approval_policy": "on-request",
    "approvals_reviewer": "auto_review",
    "sandbox_mode": "workspace-write",
}
text = original.decode()
newline = "\r\n" if "\r\n" in text else "\n"
for key, value in settings.items():
    if before.get(key) == value:
        continue
    line = f'{key} = "{value}"'
    if key not in before:
        text = line + newline + text
    else:
        pattern = rf'''(?m)^[ \t]*{key}[ \t]*=[ \t]*(?:"[^"\r\n]*"|'[^'\r\n]*')(?=[ \t]*(?:#[^\r\n]*)?\r?$)'''
        text = re.sub(pattern, lambda _: line, text, count=1)
    print(f"[dotfiles] {line}")

if tomllib.loads(text) != {**before, **settings}:
    sys.exit("Cannot safely update the top-level settings. No changes made.")
if original == text.encode():
    print("[dotfiles] Automatic approval review is already configured.")
    sys.exit(0)
if sys.argv[3] == "1":
    print(f"[dotfiles] DRY_RUN: would back up and update {path}")
    sys.exit(0)
if not os.access(path.parent, os.W_OK) or not os.access(path, os.W_OK):
    sys.exit(f"[dotfiles] No write access to {path}. Run this script from your Mac terminal.")

os.umask(0o077)
backup.mkdir(parents=True, exist_ok=True)
with (backup / "codex-config.toml").open("xb") as saved:
    saved.write(original)
print(f"[dotfiles] Backup saved to {saved.name}")
with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as staged:
    staged.write(text.encode())
try:
    if path.is_symlink() or path.read_bytes() != original:
        sys.exit("The configuration changed during the update. Please retry.")
    os.replace(staged.name, path)
finally:
    Path(staged.name).unlink(missing_ok=True)
print(f"[dotfiles] Updated {path}. Start a new Codex session.")
PY
