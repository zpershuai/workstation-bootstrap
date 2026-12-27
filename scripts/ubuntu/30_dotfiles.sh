#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

if [[ "${WITH_REX:-1}" == "1" ]]; then
  run_module "${ROOT_DIR}/scripts/mac/31_rex.sh"
fi
