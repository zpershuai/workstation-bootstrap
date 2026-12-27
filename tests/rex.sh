#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=../scripts/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/scripts/lib.sh"
cd "${ROOT_DIR}"
TEST_HOME="$(mktemp -d)"
trap 'rm -r "${TEST_HOME}"' EXIT
export HOME="${TEST_HOME}" XDG_CONFIG_HOME="${TEST_HOME}/.config"
unset WITH_HERDR WITH_REX REX_CONFIG REX_SERVER REX_CLIENT REX_BLOCK
export DRY_RUN=0

for file in scripts/mac/{15_terminal,30_dotfiles,31_rex,32_rex_plugins,36_rex_milo,37_rex_sidebar,checkhealth}.sh config/rex/workstation/openspec.sh; do
  bash -n "${file}"
done
default_plan="$(DRY_RUN=1 bash scripts/mac/30_dotfiles.sh)"
[[ "${default_plan}" != *"/herdr/config.toml"* ]] || die "Default setup included Herdr"
[[ "${default_plan}" == *"/rex/init.lua"* && "${default_plan}" == *"/rex/workstation"* ]] || die "Missing default Rex links"
herdr_plan="$(WITH_HERDR=1 DRY_RUN=1 bash scripts/mac/30_dotfiles.sh)"
[[ "${herdr_plan}" == *"/herdr/config.toml"* && "${herdr_plan}" == *"/rex/init.lua"* ]] || die "Herdr opt-in did not keep Rex enabled"
herdr_only_plan="$(WITH_HERDR=1 WITH_REX=0 DRY_RUN=1 bash scripts/mac/30_dotfiles.sh)"
[[ "${herdr_only_plan}" == *"/herdr/config.toml"* ]] || die "Rex opt-out disabled Herdr"
[[ "${herdr_only_plan}" != *"/rex/init.lua"* && "${herdr_only_plan}" != *"/rex/workstation"* ]] || die "Rex opt-out still links Rex configuration"
[[ ! -e "${XDG_CONFIG_HOME}" ]] || die "Dry run wrote files"
[[ "$(WITH_REX=0 bash scripts/ubuntu/30_dotfiles.sh)" != *"/rex/"* ]] || die "Ubuntu ignored WITH_REX=0"
[[ "$(DRY_RUN=1 bash scripts/ubuntu/37_rex_sidebar.sh)" == *"would build Rex Sidebar"* ]]
ensure_dir "${XDG_CONFIG_HOME}/rex"
ln -s "${ROOT_DIR}/README.md" "${XDG_CONFIG_HOME}/rex/init.lua"
bash scripts/ubuntu/30_dotfiles.sh
[[ "$(readlink "${XDG_CONFIG_HOME}/rex/init.lua")" == "${ROOT_DIR}/config/rex/init.lua" ]]
bash scripts/mac/31_rex.sh
[[ "$(readlink "${XDG_CONFIG_HOME}/rex/init.lua")" == "${ROOT_DIR}/config/rex/init.lua" ]]
[[ "$(readlink "${XDG_CONFIG_HOME}/rex/workstation")" == "${ROOT_DIR}/config/rex/workstation" ]]
[[ "$(readlink "${XDG_CONFIG_HOME}/rex/rex_sidebar_block.lua")" == "${ROOT_DIR}/config/rex/rex_sidebar_block.lua" ]]
[[ "$(DRY_RUN=1 bash scripts/mac/37_rex_sidebar.sh)" == *"would build Rex Sidebar"* ]]
[[ "$(DRY_RUN=1 bash scripts/mac/37_rex_sidebar.sh --test)" == *"would test Rex Sidebar"* ]]
[[ ! -e "${HOME}/.local/share/rex/workstation/rex-sidebar" ]] || die "Sidebar dry run wrote files"
[[ "$(readlink "${TEST_HOME}"/.dotfiles_backup/*/init.lua)" == "${ROOT_DIR}/README.md" ]]

if command -v rex >/dev/null 2>&1; then
  rex_bin="$(command -v rex)"
else
  rex_bin="/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
fi
if [[ -x "${rex_bin}" ]]; then
  "${rex_bin}" config check --json | jq -e '
    (.diagnostics | length == 0) and .bindings >= 90 and
    ([.actions[].name] | contains(["ws_files", "ws_browser", "ws_openspec_tool", "ws_agents"]))'
fi
if command -v luajit >/dev/null 2>&1; then
  luajit tests/rex.lua
else
  lua tests/rex.lua
fi
log "Rex checks passed"
