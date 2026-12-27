# Rex on macOS and Linux

## Linux host

Install the Rex CLI on the Linux host and start its local server. From the repository root, run the following as the account that owns the Rex session.

```bash
bash scripts/ubuntu/30_dotfiles.sh
bash scripts/ubuntu/37_rex_sidebar.sh
rex actions --json | jq -r '.actions[].name' | grep '^rex_sidebar_'
```

The first command links the Rex configuration and backs up conflicts. Ubuntu bootstrap runs this step unless `WITH_REX=0`. The second command builds the [right sidebar](#right-sidebar) and reloads Rex. The last command uses jq to check that the server offers `rex_sidebar_git` and `rex_sidebar_openspec`. Linux uses the terminal panel and reads the current user's foreground process and shell directory through `/proc`. No graphical desktop is required.

When connecting from a Mac, update this checkout on **both hosts**. Run `bash scripts/mac/37_rex_sidebar.sh` on the Mac too. Older Mac builds always open the standalone tools for remote panes.

## macOS setup

This profile follows the Herdr Desktop `main-agent-ids` shortcuts. Herdr and its sessions stay in place. Run these commands from the repository root with Rex open on the same Mac.

If upgrading from the custom **Rex Navigator** sidebar, use the old bindings before updating: in each tab where its zoom hid other panes, press **Ctrl+Q then z** to restore them. Then press **Ctrl+Q then t** until the custom sidebar is off. This docks the working panes back into their tabs; reloading alone does not stop the old sidebar.

```bash
# Preview the changes
DRY_RUN=1 bash scripts/mac/31_rex.sh --plugins

# Link the configuration, install the tools and load the profile
bash scripts/mac/31_rex.sh --plugins
```

The standalone script finds the Rex CLI inside Rex.app when it is missing from PATH. It requires jq. The plugin install also uses Git, curl, shasum, Python 3, npm and Node 22 or newer. Use `--apply` instead of `--plugins` for the local configuration without downloading tools. Existing conflicting files are moved to `~/.dotfiles_backup/<timestamp>/`.

Bootstrap links the Rex configuration by default and backs up conflicting files before replacing them. Use `WITH_REX=0 ./setup.sh` to leave existing Rex configuration untouched. Install Rex.app and any plugins separately.

When one Mac client accepts remote actions, activation selects SauceCodePro Nerd Font at 16 pt, dark appearance, ligatures off and copy on selection off. It turns off **Tint with Theme** for the interface and keeps the terminal palette. The focus border uses the system accent (blue on this Mac) at 70% opacity and slides between panes. If Remote Control is off or several clients are connected, press Cmd+Shift+P in Rex and choose **Apply Herdr font and dark appearance**. The configuration and plugins load independently of Remote Control.

## Keys

Press Ctrl+Q, release it, then press the second key. Ctrl+B stays available to tmux.

| After Ctrl+Q | Operation |
| --- | --- |
| `?` | Shortcuts |
| `c`, `n`, `p`, `1–9`, `0` | New tab, next, previous, tabs 1–9, tab 10 |
| `v` or `%`, `b` or `"` | Split right or down |
| `h j k l` or arrow keys | Focus a pane without wrapping |
| `x` | Close the focused pane, or close the tab if it has only one pane |
| `z`, `[` | Zoom, native copy mode |
| `u` | Clear the focused terminal's screen and scrollback, keeping the current line |
| `a` or Ctrl+Q | Forward Ctrl+Q |
| `s` | Rex Change Session across hosts; Cmd+K does the same |
| `J`, `K`, `t` | Next workspace, previous workspace, toggle Rex sidebar |
| `Tab` | Search tabs in the current workspace only |
| `e` | Toggle Rex Activity (the eye in the toolbar); Cmd+. does the same |
| `R` | Jump to the next agent waiting for input; do nothing if none are waiting |
| `r` | Toggle the Mac app's Quick Terminal |
| `w` | Enter an HTTP(S) URL, hostname or local port |
| `f`, `G` | Milo file tree, rex-info |
| `g`, `o` | Right sidebar with Git changes and OpenSpec |
| `O` | Floating OpenSpec browser |

When the managed Neovim runs directly in a Rex pane, Ctrl+H/J/K/L in Normal mode moves to a Neovim split first, then to a Rex pane at the edge. Rex passes these keys through when Vim or Neovim runs in the foreground. For other programs, Rex moves to the adjacent pane and passes unmatched keys back to the terminal except Ctrl+L. Use Cmd+Option+Arrow to move directly between Rex panes.

Cmd+N creates a named workspace on a host you choose. Ctrl+1–9 switches workspaces. Cmd+1–9 switches tabs. Cmd+[ and Cmd+] cycle through coding agents across workspaces on the local server, or within the current workspace when connected to a remote host. Cmd+Shift+Left/Right navigates focus history. Cmd+Option+O opens the floating OpenSpec view.

Rex has no Prompts panel on **Ctrl+Q then i**. Use **Cmd+Shift+Up/Down** to jump between marked shell prompts in the focused pane.

## Right sidebar

The right sidebar is [HanryYu/rex-sidebar](https://github.com/HanryYu/rex-sidebar) with the [OpenSpec patch](../config/rex/workstation/rex-sidebar.patch) from this repository. It is a pane in the Rex layout, so it follows splits, zoom, tabs and the theme.

```bash
bash scripts/mac/37_rex_sidebar.sh
```

The script needs Git, Cargo with Rust 1.91 or newer, and Python 3.9 or newer. It fetches the pinned upstream commit, applies the patch, builds the panel and installs it in `~/.local/share/rex/workstation/rex-sidebar`, then reloads Rex. It does not run the upstream installer, so `init.lua` stays a link and no agent hooks are added. Rerun it after changing the patch. The script backs up the previous build under `~/.dotfiles_backup/` and preserves sidebar preferences. `checkhealth.sh` warns when the build is older. A first install shows only **Changes**, **Commit staged** and **OpenSpec** in the mouse-driven panel. **Sidebar Settings** in the command palette changes this and is kept across rebuilds.

On a fresh install, starting an agent leaves the sidebar closed. Existing installs keep their preferences. To disable automatic opening on an existing install, open **Sidebar Settings → Auto-show for agents** and deselect all agents.

Focus a coding agent pane such as Claude Code or Codex, or a plain shell, then press **Ctrl+Q then g** for the **Git** tab or **Ctrl+Q then o** for the **OpenSpec** tab. The two tabs share one sidebar and show separate pages. The other tab's shortcut switches tabs; the active tab's shortcut closes the sidebar. In the sidebar, click a tab, or press **1**, **2**, **[** or **]**. It attaches to the agent's project, or to the shell's current directory and follows `cd`. A pane running another program, such as Vim, is refused until that program exits. Without the sidebar installed, **g** and **o** open Lazygit and the OpenSpec browser instead.

The sidebar always takes the right edge of the whole Rex window, beside every pane, and slides in from the right. If a pane is zoomed, opening the sidebar restores the layout first. Each window has at most one sidebar. While it is open, it follows the focused agent pane: focusing another agent pane, switching to a tab with one, or moving the agent pane to another tab moves the sidebar to that pane's project. Within a tab the sidebar is replaced in place, keeping its width and tab, so the other panes do not resize. Focusing a shell that has not opened the sidebar yet, or a zoomed pane, leaves it in place. When Rex evens out the columns, the sidebar returns to its width.

The tabs stay above the project and branch while the details scroll. In remote sessions, **g** and **o** request the sidebar on the host that owns the pane. If the host lacks the requested sidebar action, the shortcuts fall back to Lazygit and `openspec view` there. Rex 1.1 or later also supports an optional keyboard-only native block.

### Git

- Click **Changes** for the combined diff against `HEAD`. Click a file or press Enter for its individual diff. The file list groups modifications (amber), additions including untracked files (green), renames (purple), deletions and conflicts (red). Click a heading to fold it.
- Click **+** to stage a file or **−** to unstage it. Space does the same for the focused file. Partially staged files have two rows. Staging the working copy stages all remaining edits in that file. Use Lazygit for individual hunks and conflicts.
- **Commit staged** prompts for a message and commits only staged changes. The file list displays up to 500 rows.

### OpenSpec

- If there is no OpenSpec workspace or no active change, click a suggested command to copy it. Edit the example change name before running the command in a terminal.
- The summary shows active changes and task progress. Expand a change to preview its proposal, design, tasks and spec deltas. Click a checkbox row or press Enter to update `tasks.md`. Fenced code examples are ignored. In the mouse panel, lists with more than four tasks put pending work first and fold completed tasks. **Show more** expands a long description.
- On a change or its children, **a**, **v** and **x** copy the corresponding `/opsx:apply`, `/opsx:verify` or `/opsx:archive` command. The **Copy command** rows in the mouse panel do the same.
- **Archive** followed by **Confirm**, or **Shift+A** twice on the change, runs `openspec archive <change> --yes`. This requires the local OpenSpec CLI. Esc or a project switch cancels the confirmation.

To remove it, delete `~/.local/share/rex/workstation/rex-sidebar` while Rex is closed and run `rex config reload`.

## Navigation pickers

Press **Cmd+N** to choose **This Mac** or a host known to Rex, then enter the workspace name. The current host is first. With only the local host, Rex goes straight to the name prompt. Esc at either step cancels creation. If the selected host is unavailable, creation fails without creating a local workspace.

Press Ctrl+Q then **s**, or use **Cmd+K**, to open Rex's native **Change Session**. It lists local and remote sessions by host.

Press Ctrl+Q then **Tab** to search tabs in the current workspace without listing tabs in other workspaces. This uses the Rex command palette and leaves the sidebar unchanged.

The optional [Tab Numbers for Rex add-on](https://github.com/manishprivet/.dotfiles/tree/665f0b277848408b8ae22465815dd6a79bd2b1c8/.config/rex/extensions/tab-numbers) is a separate local install. Bootstrap does not copy the customized watcher or install its `local.rex.tab-numbers` LaunchAgent. For a same-Mac restore, recover both from the local backup before starting the service. Keep the matching `~/.local/state/rex/tab-numbers/` title records to restore original labels; do not copy those records to a different Rex host. On another Mac, the LaunchAgent's executable, config and log paths need to match that machine.

Numbering restarts in each session and changes the actual tab labels. Unnamed tabs use terminal-reported titles rather than Rex's generated titles. **Ctrl+Q then Tab** shows the number only once. To turn off numbering and restore original labels, run `launchctl disable gui/$(id -u)/local.rex.tab-numbers`, then `launchctl bootout gui/$(id -u)/local.rex.tab-numbers` and `rex do ~/.config/rex/extensions/tab-numbers/watcher.lua --all mode=remove`.

## Rex toolbar

For the numbered top tabs, choose **Settings → Interface → Toolbar → Toolbar Layout → Above**, and set **Toolbar Behavior → Always Show**. The top bar lists tabs from the current session. Use **Left** instead if you prefer the native sidebar; **Ctrl+Q then t** or **Cmd+B** toggles the sidebar. Toolbar settings are local to the Rex app and aren't applied by bootstrap.

**Ctrl+Q then z** and **Cmd+Shift+Enter** both use Rex's native pane zoom.

## Tools and limits

- `--plugins` installs Amber 0.2.3, Leaf 0.21.2 and rex-info 0.6.0 under `~/.local/share/rex/workstation`. Amber restores the Leaf Lua integration at the commit in [amber-lock.json](../config/rex/workstation/amber-lock.json). Review plugin changes before updating. Plugins execute with the Rex account's privileges. Amber updates can write the tracked lockfile. Keep the Leaf binary and its Lua module in sync.
- **Browser** opens Leaf's built-in WebKit in a 75% right split without taking focus. If the current pane is zoomed, Rex restores the split layout so the browser is visible. Exact hosts in `~/.config/leaf/chrome-allowlist.txt` open in Google Chrome. If the file is absent, DMS is the fallback. Subdomains and redirects are not followed by the router. The separate Leaf palette action uses Leaf's defaults. Remote browser panes require Leaf with WebKit on the host.
- **Files** opens `milo outline` beside the current pane. In a repository, the tree starts at the worktree root even when the pane is in a subdirectory. Use `/` to find a file and Enter or double-click to open it. On the local Mac, run `bash scripts/mac/36_rex_milo.sh` to build the optional Leaf-enabled version alongside stock Milo. Markdown, PDF, EPUB, supported Office formats, HTML and tabular documents open in a floating Leaf reader when Leaf is available and installed outside the browsed tree. Source files and **Actions → Read in Milo** still use Milo. Press `q` to close the reader and return to the tree. Quit and reopen any running Milo panel to pick up the build. On other hosts, install [Milo](https://github.com/mcc0x/milo#install) on the login shell's `PATH`; those panels still use Milo's reader. Neither version enables usage reporting or automatic layouts from this profile.
- **Standalone tools** hide and reattach within the same tab. Quit a tool to release its process and reopen it for a different project. The floating OpenSpec browser uses fzf, bat and Neovim. Ctrl+R refreshes it.
- **Activity** shows status reported by programs to Rex. Direct Agent shortcuts also recognize supported foreground coding agents that have not reported a status. The waiting shortcut only considers agents that reported they are blocked.
- **Recovery** is separate. To enable tracking, run `bash scripts/mac/31_rex.sh --tracker`. This installs ekristen/rex-resurrect and starts a background tracker on supported systems. Automatic command replay stays off. Cmd+Option+R previews tracked agents. The plugin's **Resume Tracked Agents** action writes resume commands into eligible shells. No Herdr snapshots are imported.

## Checks and rollback

Run `bash tests/rex.sh` with LuaJIT or Lua installed. It uses a temporary home and tests config loading, backups, repeated linking, navigation and routing. Run `bash scripts/mac/37_rex_sidebar.sh --test` with Lua and the Rex CLI installed and Rex running. This applies the patch in a temporary checkout and runs the Python, Rust and Lua suites without installing anything. Run `bash scripts/mac/checkhealth.sh` after deployment to verify the links.

To roll back, close tool panes, stop the optional tracker if enabled, unlink only the managed `init.lua`, `workstation` and `rex_sidebar_block.lua` symlinks, and restore any originals from the timestamped backup. Reload from Rex's command palette. Mac appearance settings persist independently and can be changed in Settings.
