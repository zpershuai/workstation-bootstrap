#!/usr/bin/env bash
set -euo pipefail

# Herdr may return the device status before the Kitty reply. Queue a real
# graphics and cell-size response before Leaf starts its own capability probe.
for bin in "${HOME}/.local/bin/leaf" "${HOME}/.local/share/rex/workstation/bin/leaf" \
  /opt/homebrew/bin/leaf /usr/local/bin/leaf "$(command -v leaf || true)"; do
  if [[ -x "${bin}" && -f "${bin}" ]]; then
    if [[ -t 0 && -t 1 ]]; then
      original="$(stty -g)"
      trap 'stty "${original}"' EXIT
      stty -icanon -echo
      printf '\033_Gi=31,s=1,v=1,a=q,t=d,f=24;AAAA\033\\\033[16t'
      sleep 0.15
    fi
    "${bin}" browser --webkit "$@"
    exit 0
  fi
done
echo "找不到 Leaf，请先安装 Leaf 或改用 Chrome。" >&2
exit 1
