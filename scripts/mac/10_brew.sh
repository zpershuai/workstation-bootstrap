#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

BREWFILE="${ROOT_DIR}/brew/Brewfile"
[[ -f "${BREWFILE}" ]] || die "Missing ${BREWFILE}"

if is_dry_run; then
  run_or_preview brew bundle --file "${BREWFILE}"
  awk -F'"' '/^(brew|cask) / { print "  " $1 $2 }' "${BREWFILE}"
  exit 0
fi

if ! command -v brew >/dev/null 2>&1; then
  log "Homebrew not found; installing"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  load_homebrew_env
fi

# Preserve standalone apps and let Bundle upgrade Homebrew-managed copies.
has_standalone_app() {
  local cask="$1" metadata
  command -v python3 >/dev/null 2>&1 || return 1
  metadata="$(brew info --cask --json=v2 "${cask}")" || return 1
  CASK_JSON="${metadata}" python3 - <<'PY'
import json
import os
from pathlib import Path
import shutil
import subprocess

app_dirs = (Path("/Applications"), Path.home() / "Applications")
for cask in json.loads(os.environ["CASK_JSON"]).get("casks", []):
    for artifact in cask.get("artifacts", []):
        if not isinstance(artifact, dict):
            continue
        for app in artifact.get("app") or []:
            if isinstance(app, str) and any((root / app).is_dir() for root in app_dirs):
                raise SystemExit(0)
    ids = cask.get("bundle_id") or []
    if isinstance(ids, str):
        ids = [ids]
    if shutil.which("mdfind"):
        for bundle_id in ids:
            result = subprocess.run(["mdfind", f"kMDItemCFBundleIdentifier == '{bundle_id}'"],
                                    stdout=subprocess.PIPE)
            if result.returncode == 0 and result.stdout.strip():
                raise SystemExit(0)
raise SystemExit(1)
PY
}

while read -r cask; do
  if brew list --cask "${cask}" >/dev/null 2>&1; then
    continue
  fi
  if has_standalone_app "${cask}"; then
    log "Skipping ${cask}: standalone app detected"
    export HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:-} ${cask}"
  fi
done < <(awk -F'"' '/^cask / { print $2 }' "${BREWFILE}")

brew bundle --file "${BREWFILE}"
