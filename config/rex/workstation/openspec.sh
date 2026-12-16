#!/usr/bin/env bash
set -euo pipefail

# Standalone pane command. Resolve the nearest OpenSpec workspace, even in a subdir.
while [[ ! -d "${PWD}/openspec" && "${PWD}" != "/" ]]; do
  cd ..
done
if [[ ! -d "${PWD}/openspec" ]]; then
  printf '%s\n' 'No openspec/ in this directory or its parents. Press Enter to close.'
  read -r _ || true
  exit 0
fi

# fzf quotes {} for its shell. Keep edits explicit and reload the preview on return.
export SHELL=/bin/bash
find openspec -type f -name '*.md' -print0 |
  fzf --read0 --layout=reverse --prompt='OpenSpec > ' --preview-window='down,70%,wrap' \
    --header='Enter edit · Ctrl+R refresh · Esc close' \
    --preview='bat --paging=never --color=always --style=plain -- {}' \
    --bind='enter:execute(nvim -- {})+refresh-preview,ctrl-r:reload(find openspec -type f -name "*.md" -print0)+refresh-preview' \
    >/dev/null || [[ "$?" -eq 130 ]]
