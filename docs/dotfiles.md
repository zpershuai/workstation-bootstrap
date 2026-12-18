# Dotfiles Inventory

This document inventories dotfiles and config directories found in the current home directory. It is meant as a reference for deciding what to bring into this repo and what to leave system-managed.

## Top-level dotfiles (home)

- Setup leaves `~/.zshrc`, `~/.zprofile`, `~/.oh-my-zsh/` and `~/.config/fzf/fzf.zsh` untouched. Fish initializes fzf directly.
- `~/.config/fish/`: primary interactive shell configuration. `fish_plugins` lists optional plugins; installed plugin files and `fish_variables` remain local.
- `~/.config/starship.toml`: shared prompt configuration for fish.
- `~/.tmux.conf`: repo-managed tmux entrypoint that layers local overrides on top of the external tmux repo.
- `~/.tmux/`: external tmux configuration repo and plugin data.
- `~/.gitconfig`: Git user config (name/email, aliases, etc.).
- `~/.profile`: legacy shell profile; may be used by non-zsh shells.
- `~/.ssh/`: SSH keys and config (sensitive; do not commit).
- `~/.npm/`: npm cache and global state.
- `~/.bun/`: Bun runtime cache and globals.
- `~/.cache/`: general application caches (usually not tracked).
- `~/.local/`: user-local data and binaries (tool-specific).
- `~/.dotfiles/`: existing dotfiles repo or staging directory.
- Codex keeps its data and configuration in `~/.codex/` or `$CODEX_HOME`. The default setup leaves these files untouched. To preview automatic approval review, run `DRY_RUN=1 bash scripts/mac/34_codex_permissions.sh`. Run it without `DRY_RUN=1` to back up the existing config and enable `on-request` with `auto_review` and the `workspace-write` sandbox. New sessions can request review for protected Git writes. Review can still deny a request.
- `~/.claude` links to the external configuration only with `WITH_CLAUDE=1`. Existing local Claude data stays untouched by default.
- `~/.supermaven/`: Supermaven config/cache.
- `~/.cc-switch/`: CC Switch app data.
- `~/.sogouinput/`: Sogou Input method data.
- `~/.viminfo`: Vim history (not usually tracked).
- `~/.zcompdump*`, `~/.zsh_history`, `~/.zsh_sessions/`: zsh cache/history (not tracked).
- `~/.DS_Store`, `~/.CFUserTextEncoding`, `~/.Trash/`: macOS system files (ignore).

## XDG config directory

- `~/.config/karabiner/`: Karabiner-Elements rules and profiles.
- `~/.config/nvim/`: Neovim configuration.
- `~/.config/uv/` remains local. The Brewfile installs uv.
- `~/.config/yazi/` links to the repo when Yazi is installed.

## Git-backed dotfiles/configs

These dotfile directories are Git repositories. If the remote repo name starts with `zpershuai`, it is marked as a personal project.

- `~/.tmux/` -> `git@github.com:zpershuai/tmux.git` (personal)
- `~/.config/nvim/` -> `git@github.com:zpershuai/nvim.git` (personal)
## Notes for migration

- Prefer moving shell/editor configs into `config/` and symlinking via `scripts/mac/30_dotfiles.sh`.
- Ghostty starts fish explicitly from `config/ghostty/config`.
- With `WITH_HERDR=1`, `~/.config/herdr/config.toml` links to `config/herdr/config.toml`. Sessions, logs, sockets and plugins stay local. The clipboard shortcuts depend on the clipboard bridge plugin.
- Herdr TUI uses its host terminal’s font. Herdr Desktop keeps its terminal font in the separate `~/.config/herdr-app/settings.json` repository.
- Setup and health checks manage [Rex](rex.md) `init.lua` and `workstation/` links under `$XDG_CONFIG_HOME/rex` (normally `~/.config/rex`) by default. Set `WITH_REX=0` to skip them. Rex.app and plugins require a separate install.
- `~/.tmux.conf` should stay linked to `config/tmux/tmux.conf`, which sources `~/.tmux/.tmux.conf` before applying repo-local overrides.
- Keep secrets and private keys out of git (SSH keys, tokens, API keys).
- Cache/history directories should stay local and untracked.
