# Dotfiles & Machine Bootstrap (macOS-first)

> Goal: Turn a freshly installed machine into my daily dev environment in a repeatable, auditable, and idempotent way.
>
> Scope (Phase 1): macOS  
> Ubuntu currently supports [Rex configuration and the optional sidebar](docs/rex.md#linux-host).
> Out of scope: Windows

---

## Why this repo exists

I already have a working macOS setup. The problem is that my configuration is scattered across:

1. Homebrew installed packages (CLI tools + GUI apps via cask)
2. Global npm tools (Codex and OpenSpec)
3. Core dev trio: **fish + tmux + neovim**
4. Dotfiles and configs distributed in different places
5. Some configs are **their own Git repos** (e.g., `~/.config/nvim` might be managed elsewhere)

This repository standardizes everything into a single source of truth and provides a one-command setup flow.

---

## Design principles (keep it boring and reliable)

- **Idempotent**: Safe to run multiple times; no duplicated installs or broken links.
- **Minimal surprises**: Separate “install software” from “restore configs”.
- **Source-of-truth files**:  
  - Brew packages live in `brew/Brewfile`  
  - Global npm packages live in `npm/packages.txt`  
  - Dotfiles live in `config/` (or via external repos)
- **Safe linking**: Existing files are backed up before being replaced by symlinks.
- **Extensible**: macOS first; Ubuntu later with the same structure.

---

## High-level workflow

Setup is split into modules:

1. **Environment gate** (`scripts/mac/check_env.sh`)  
   Verify tools and auth (git/ssh/gh) before any clone/pull, and auto-install Homebrew if missing.
2. **Prerequisites** (Xcode CLT, Homebrew, core tools)
3. **Fonts**  
   Copy fonts from `misc/fonts/` into `~/Library/Fonts`.
4. **Install software**  
   - `brew bundle` from `brew/Brewfile`
   - With `WITH_HERDR=1`, install Herdr when missing. Keep existing standalone installations.
   - `npm install -g` from `npm/packages.txt`
5. **External config repos**  
   Manifest-driven clone/pull from `repos/repos.lock`.
6. **Restore configs (dotfiles)**  
   Symlink `config/` files into `$HOME` and `$XDG_CONFIG_HOME`.

---

## Repository layout

Current structure:

dotfiles/
setup.sh                    # entrypoint
README.md

scripts/
lib.sh                    # logging, backup, safe_link helpers
mac/
check_env.sh             # environment gate (macOS)
00_prereq.sh
05_fonts.sh              # install fonts from misc/
backup_test.sh           # move managed dotfiles to backup for testing
checkhealth.sh           # verify links and setup state
dotfiles_only.sh         # run check_env + repos + dotfiles
10_brew.sh
15_terminal.sh          # optional Herdr installs
20_npm.sh
25_repos.sh            # clone/pull external config repos (manifest-driven)
30_dotfiles.sh
31_rex.sh              # Rex configuration and standalone activation
32_rex_plugins.sh      # optional dependencies invoked by 31_rex.sh
33_herdr_browser.sh    # optional Herdr Desktop Leaf WebKit and Chrome dialog
35_herdr_leaf.sh       # optional Leaf menu in the Herdr Desktop tab bar
40_macos_defaults.sh   # optional: system defaults
ubuntu/                   # reserved for future
00_prereq.sh
10_apt.sh
20_npm.sh
25_repos.sh
30_dotfiles.sh

brew/
Brewfile

npm/
packages.txt
claude.txt               # optional Claude Code

repos/
repos.lock               # external git repos manifest (url + dest + ref)

config/
fish/config.fish
ghostty/config
herdr/config.toml
rex/
starship.toml
tmux/tmux.conf
git/gitconfig
git/gitignore_global
yazi/yazi.toml
yazi/keymap.toml
…etc

misc/
fonts/                   # bundled fonts to install locally
dotfiles/                # platform-agnostic scripts from ~/.dotfiles

---

## Managing dotfiles that are separate Git repos

### Problem
Some configs are already standalone repos (e.g., my Neovim config).  
I want a clean bootstrap repo, not a nested Git mess.

### Solution (default): Manifest-driven external repos
- Keep a manifest file: `repos/repos.lock`
- During setup, clone/pull each repo to a controlled location:
  - default: `~/.dotfiles.d/repos/<name>`
- Then symlink from the correct target location:
  - example: `~/.config/nvim -> ~/.dotfiles.d/repos/nvim`

This keeps versioning clean and makes the setup reproducible.

### Shell stack
Primary interactive shell is `fish`, with `starship` as the prompt.

- `fish`, `starship`, `fzf`, and `zoxide` are installed from `brew/Brewfile`
- Interactive `ls`, `ls -la`, and `ls -lt` use `eza` from the Brewfile to show file icons with a Nerd Font. Pipes, redirects, and unsupported options such as `-f` and `-F` use `/bin/ls`, as does the wrapper when `eza` is missing.
- `ghostty` is configured to start `fish` explicitly
- after bootstrap, switch the login shell with:

```bash
chsh -s "$(command -v fish)"
```

Fish initializes fzf directly. Setup leaves Zsh files and Oh My Zsh plugins untouched. Existing links can continue to use `config/zsh/` and `config/fzf/fzf.zsh`. Some helper scripts still use the system `/bin/zsh`.

### Default and optional software

[Rex](docs/rex.md) is the default workspace: setup links its configuration and health checks verify the links. Setup backs up conflicting Rex configuration before linking it; `WITH_REX=0` leaves it untouched. Install Rex.app and any plugins separately. Setup and health checks skip Herdr by default without removing existing Herdr apps or settings. For a Herdr-only setup, use `WITH_HERDR=1 WITH_REX=0 ./setup.sh`.

The Brewfile lists direct dependencies. Homebrew resolves supporting libraries. The font installer uses the bundled SauceCodePro font for Ghostty and Herdr. The terminal module checks for an existing [Herdr CLI](https://herdr.dev/tui/docs/install/) and, on Apple silicon, [Herdr Desktop](https://formulae.brew.sh/cask/herdr-app) before installing either one. Desktop settings and plugins stay local.

Use `DRY_RUN=1 ./setup.sh` to preview the plan without installing software, contacting remotes or changing links. Run `bash scripts/mac/check_env.sh` separately for live authentication checks.

| Option | How to enable |
| --- | --- |
| Claude Code and the external Claude configuration | `WITH_CLAUDE=1 ./setup.sh` and `WITH_CLAUDE=1 bash scripts/mac/checkhealth.sh` |
| Herdr installation, configuration and health checks | `WITH_HERDR=1 ./setup.sh` and `WITH_HERDR=1 bash scripts/mac/checkhealth.sh` |
| Skip Rex configuration and health checks | `WITH_REX=0 ./setup.sh` and `WITH_REX=0 bash scripts/mac/checkhealth.sh` |
| Herdr Desktop Leaf menu | With Leaf installed and the personal `main-agent-ids` layout active, run `bash scripts/mac/33_herdr_browser.sh` if the browser dialog is missing, then `bash scripts/mac/35_herdr_leaf.sh`. |
| Codex automatic approval review | `bash scripts/mac/34_codex_permissions.sh` updates an existing local Codex config. Start a new session after it runs. |
| Yazi with preview and archive tools | `brew install yazi chafa sevenzip` then `bash scripts/mac/30_dotfiles.sh` |
| htop for the Neovim shortcut | `brew install htop` |
| Motrix | `brew install --cask motrix` |

In Herdr Desktop, press Ctrl+Q then w to enter a port or URL. Enter opens Leaf WebKit on the right. The launcher queries Kitty graphics before starting Leaf so Herdr has time to respond. Chrome handles exact host matches in `~/.config/leaf/chrome-allowlist.txt` (DMS by default) and the Chrome button.

The npm module keeps an executable `~/.local/bin/openspec` if present. Otherwise it installs `@fission-ai/openspec`. Existing software stays installed when removed from the default manifests.

### Optional Fish plugins

After linking the Fish configuration, restore Fisher and nvm.fish from `config/fish/fish_plugins`. On a machine that does not already have Fisher, run:

```bash
mkdir -p "$HOME/.config/fish/functions"
curl -fsSL https://raw.githubusercontent.com/jorgebucaran/fisher/4.4.8/functions/fisher.fish \
  -o "$HOME/.config/fish/functions/fisher.fish"
fish -c 'fisher update' </dev/null
```

If Fisher is already installed, run only the last command. Fish universal variables and installed plugin files stay local; put credentials in `~/.config/secrets/env` instead of universal variables.

### Manifest format (example)
`repos/repos.lock`:

name   url                               dest                               ref(optional)

nvim     git@github.com:xxx/nvim.git       ~/.dotfiles.d/repos/nvim            main
tmux     git@github.com:xxx/tmux-conf.git  ~/.dotfiles.d/repos/tmux            v1.2.0

Rules:
- `name`: unique identifier
- `url`: git clone URL (SSH recommended)
- `dest`: absolute path where repo should live
- `ref`: optional (branch/tag/commit). If omitted, use default branch.

---
Usage

Fresh machine bootstrap

git clone <this-repo> ~/dotfiles
cd ~/dotfiles
./setup.sh

Run pieces

bash scripts/mac/check_env.sh
bash scripts/mac/05_fonts.sh
bash scripts/mac/10_brew.sh
bash scripts/mac/15_terminal.sh
bash scripts/mac/20_npm.sh
bash scripts/mac/checkhealth.sh
bash scripts/mac/dotfiles_only.sh
bash scripts/mac/25_repos.sh
bash scripts/mac/30_dotfiles.sh

Check installed packages with `brew bundle check --file=brew/Brewfile --no-upgrade`. The Brewfile covers the baseline only. Forced bundle cleanup can remove optional software, separately installed Herdr packages and project toolchains.

⸻

Environment Gate (check_env)

Why: catch missing tools and auth issues before cloning external repos.

Run:
	bash scripts/mac/check_env.sh

Common failures & fixes
	•	Missing SSH key:
	•	ssh-keygen -t ed25519 -C "your_email@example.com"
	•	eval "$(ssh-agent -s)"
	•	ssh-add --apple-use-keychain ~/.ssh/id_ed25519
	•	pbcopy < ~/.ssh/id_ed25519.pub
	•	Add the public key to your Git host
	•	Permission denied(publickey):
	•	ssh -T git@github.com
	•	Verify the key is added to the Git host and loaded in ssh-agent
	•	repos.lock format error:
	•	Each line must be: name url dest [ref]
	•	gh not logged in (HTTPS repos):
	•	gh auth login

⸻

Dotfiles (macOS)

Design principles
	•	Idempotent: safe to run repeatedly
	•	Backups: existing files are moved to ~/.dotfiles_backup/<timestamp>/
	•	External repos: git-backed configs are cloned into ~/.dotfiles.d/repos and linked

Shell layout
	•	~/.config/fish -> config/fish (primary interactive shell config)
	•	~/.config/starship.toml: symlink to config/starship.toml
	•	~/.config/ghostty -> config/ghostty
	•	~/.config/herdr/config.toml -> config/herdr/config.toml (only with WITH_HERDR=1)
	•	~/.tmux.conf: symlink to config/tmux/tmux.conf (repo-managed tmux entrypoint)
	•	config/tmux/tmux.conf sources ~/.tmux/.tmux.conf from the external tmux repo, then applies local overrides like the default shell
	•	Ghostty starts fish explicitly; run `chsh -s "$(command -v fish)"` to make other login-shell consumers default to fish too

Git config
	•	~/.gitconfig includes ~/.config/git/.gitconfig.base and ~/.gitconfig.local
	•	Keep identity in ~/.gitconfig.local (not in repo)
	•	Repo dotfiles are non-hidden (no leading dot); setup links them to hidden paths in $HOME

Yazi config
	•	~/.config/yazi -> config/yazi when yazi is installed
	•	Default behavior is tuned for coding workflows: show hidden files, natural sort, larger preview pane
	•	Text/code files open in `$EDITOR` (default `nvim`)

Add a new config
	•	IN_REPO: put file/dir under config/ and add a safe_link in scripts/mac/30_dotfiles.sh
	•	EXTERNAL_REPO: add entry to repos/repos.lock and link from ~/.dotfiles.d/repos/<name>
	•	MISC snapshots: place app-specific data under misc/ and link from scripts/mac/30_dotfiles.sh

Secrets
	•	Local secrets live at ~/.config/secrets/env (ignored by git)
	•	Source it from shell config if present
	•	Git identity stays in ~/.gitconfig.local


⸻

Safety & secrets
	•	Do NOT commit secrets:
	•	API keys, tokens, private SSH keys, personal certificates
	•	Prefer:
	•	~/.config/secrets/env (ignored by git)
	•	Fish loads this file when present via `load_posix_env`

⸻

Future: Ubuntu support

Planned mapping:
	•	brew bundle -> apt + snap/flatpak (to be decided)
	•	npm global tools and dotfiles logic remains similar
	•	keep the same manifest approach for external repos

⸻

Open questions (for discussion with Codex)
	1.	External repos: do we want to support “pin to commit hash” for reproducibility?
	2.	Where should repos live by default: ~/.dotfiles.d/repos or ~/Workspace?
	3.	Should we use stow/chezmoi later, or keep safe_link as the core?
	4.	Do we want optional modules (macOS defaults, fonts, login items, etc.)?

⸻

Non-goals (for now)
	•	Windows initialization
	•	Complex UI/interaction flows
	•	Full system preference automation (only if needed later)
