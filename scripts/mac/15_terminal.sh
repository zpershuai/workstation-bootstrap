#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

if [[ "${WITH_HERDR:-0}" == "1" ]]; then
  # Respect standalone installations, including those outside the login PATH.
  if ! command -v herdr >/dev/null 2>&1 && [[ ! -x "${HOME}/.local/bin/herdr" ]]; then
    run_or_preview brew install herdr
  fi

  if [[ "$(uname -m)" == "arm64" && ! -d "/Applications/Herdr.app" && ! -d "${HOME}/Applications/Herdr.app" ]] &&
    ! command -v herdr-app >/dev/null 2>&1; then
    run_or_preview brew install --cask herdr-app
  fi
fi

if [[ "${WITH_LOGO_LS:-0}" == "1" ]] && ! command -v logo-ls >/dev/null 2>&1; then
  run_or_preview brew install --cask canta2899/tap/logo-ls
fi
