#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"

DATA="${HOME}/.local/share/rex/workstation"
case "${1:-}" in
  --plugins|--tracker) ;;
  *) die "Use bash scripts/mac/31_rex.sh --plugins or --tracker" ;;
esac
if is_dry_run; then
  log "DRY_RUN: would install $1 in ${DATA}"
  exit 0
fi
need_cmd git
ensure_dir "${DATA}"
STAGE="$(mktemp -d "${DATA}/.stage.XXXXXX")"
trap 'rm -r "${STAGE}"' EXIT

checkout_plugin() {
  local repo="$1" commit="$2" dest="${DATA}/${1##*/}"
  if [[ -e "${dest}" ]]; then
    [[ "$(git -C "${dest}" rev-parse HEAD)" == "${commit}" ]] ||
      die "Unexpected version at ${dest}. Left it unchanged."
    return
  fi
  git clone --quiet --no-checkout "https://github.com/${repo}.git" "${STAGE}/repo"
  git -C "${STAGE}/repo" checkout --quiet --detach "${commit}"
  mv "${STAGE}/repo" "${dest}"
}

if [[ "$1" == "--tracker" ]]; then
  checkout_plugin ekristen/rex-resurrect a1e41e291615cd05e06bcc118931b5c4b4f6afe9
  exit 0
fi

need_cmd npm
need_cmd node
node -e 'process.exit(Number(process.versions.node.split(".")[0]) >= 22 ? 0 : 1)' ||
  die "rex-info requires Node 22 or newer"
need_cmd python3
need_cmd curl
need_cmd shasum
case "$(uname -m)" in
  arm64)
    amber_arch=arm64
    leaf_arch=aarch64
    amber_hash=d1c816a5bd4864b8d71eb8820e6356c89a189b26b9100974260e6313c259d347
    leaf_hash=13b048fdea6efdf34db1a9c31841544d32f90e36ffa0622525c696c9bb4ff538
    ;;
  x86_64)
    amber_arch=amd64
    leaf_arch=x86_64
    amber_hash=3706a1bf9721b0b182489e5c046739e70e3f2d9c1d812020d624463636d736c5
    leaf_hash=2527ae4ca8a876367f7524a666ba7d5ef331d3e38a35f40d4b8ee2f87c144bee
    ;;
  *) die "Unsupported Rex plugin platform" ;;
esac

download_release() {
  local asset="$1" digest="$2" dest="$3"
  curl --fail --location --silent --show-error --retry 2 --max-time 300 \
    "https://github.com/${asset}" -o "${dest}"
  printf '%s  %s\n' "${digest}" "${dest}" | shasum -a 256 -c -
}

checkout_plugin rawnly/amber 7f7bc83128cc22e95ee43b1e63b12072abf2fb50
ensure_dir "${DATA}/amber/bin"
ensure_dir "${DATA}/bin"
if [[ ! -x "${DATA}/amber/bin/amber" ]]; then
  download_release "rawnly/amber/releases/download/v0.2.3/amber-darwin-${amber_arch}" "${amber_hash}" "${STAGE}/amber"
  install -m 755 "${STAGE}/amber" "${DATA}/amber/bin/amber"
fi
if [[ ! -x "${DATA}/bin/leaf" ]]; then
  download_release "DeepanshuMishraa/leaf/releases/download/v0.21.2/leaf-${leaf_arch}-apple-darwin.tar.gz" "${leaf_hash}" "${STAGE}/leaf.tgz"
  tar -xzf "${STAGE}/leaf.tgz" -C "${STAGE}" leaf
  install -m 755 "${STAGE}/leaf" "${DATA}/bin/leaf"
fi
if [[ ! -x "${DATA}/node_modules/.bin/rex-info" ]]; then
  npm install --prefix "${DATA}" --no-save --ignore-scripts --no-fund --no-audit rex-info@0.6.0
fi
