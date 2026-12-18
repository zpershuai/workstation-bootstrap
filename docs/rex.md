# Rex on macOS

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
| `g`, `o` | Changes or OpenSpec in the same right sidebar |
| `O` | Floating OpenSpec browser |

When the managed Neovim runs directly in a Rex pane, Ctrl+H/J/K/L in Normal mode moves to a Neovim split first, then to a Rex pane at the edge. Rex passes these keys through when Vim or Neovim runs in the foreground. For other programs, Rex moves to the adjacent pane and passes unmatched keys back to the terminal except Ctrl+L. Use Cmd+Option+Arrow to move directly between Rex panes.

Cmd+N creates a named workspace on a host you choose. Ctrl+1–9 switches workspaces. Cmd+1–9 switches tabs. Cmd+[ and Cmd+] cycle through coding agents across workspaces on the local server, or within the current workspace when connected to a remote host. Cmd+Shift+Left/Right navigates focus history. Cmd+Option+O opens the floating OpenSpec view.

Rex has no Prompts panel on **Ctrl+Q then i**. Use **Cmd+Shift+Up/Down** to jump between marked shell prompts in the focused pane.

## Right sidebar

The [sidebar](../config/rex/workstation/rex-sidebar/) runs locally with Node 24, Git and Rex. The workstation link includes it. No npm install is needed. Use `rex config reload` after changing Lua and reopen the panel after changing TypeScript.

**Ctrl+Q then g** opens Changes. **Ctrl+Q then o** opens OpenSpec. Both shortcuts share one panel. Repeat the active shortcut to close it. Cmd+B still controls Rex's left sidebar.

### Native macOS panel

With the workstation configuration linked, run `bash scripts/mac/37_rex_sidebar.sh` to build and install the optional SwiftUI panel using the Xcode Command Line Tools. Run `rex config reload` after updating Lua. Rebuild after editing Swift. Close any previous sidebar before opening the new one.

The panel runs in a separate macOS window. It docks outside Rex's right edge when space permits and overlays the right edge otherwise. Drag its edge to change the width. It leaves terminal focus and zoom intact on launch, hides when switching apps and follows the focused terminal of the launching session. When switching Rex sessions, use either shortcut in the new session to retarget the panel. Check the project name before editing.

- Click a file or task to preview it. Drag the divider to resize the preview. Click the selected row again to dismiss it.
- **Changes** groups staged, working and untracked files. Use **+** to stage or **−** to unstage. **Commit…** asks for confirmation before committing all staged files.
- **OpenSpec** shows progress for each active change. Expand a change to browse documents and check tasks in `tasks.md`. **Apply**, **Verify** and **Archive** only copy commands for use in an agent.
- Click **×** to close. To restore the terminal sidebar, move `~/.local/share/rex/workstation/bin/rex-sidebar` out of that directory while the panel is closed. The next shortcut uses the fallback. Remote sessions keep their standalone tools.

### Terminal fallback

Without the native helper, the right pane starts at 34% of the tab width. It follows the last focused local terminal in that tab, checking about every 1.5 seconds. Other tabs pause content refresh. Press `q` to close it.

- Click a tab or press `Tab`, `1` or `2`. Click a row or use ↑/↓. Space folds a group. Enter expands the preview, J/K scroll it, and Esc returns. Press `r` to refresh or `?` for help.
- **Changes** shows ✓ for staged files and ○ for working files. Partially staged files have two rows. Space on a file stages or unstages that side. Press `c`, enter a message, then press Enter again to confirm a local commit of **all** staged files. Esc cancels. Use Lazygit for conflicts or hunk editing.
- **OpenSpec** searches upwards for `openspec/`. It shows active changes, proposal, design, spec deltas and tasks. Space on a task updates its checkbox in `tasks.md`. If the file changed since the last read, refresh and retry. On a change or its children, `a`, `v` and `x` copy `/opsx:apply`, `/opsx:verify` and `/opsx:archive` with the change name. Paste into an agent that supports these commands. Copying runs nothing.
- **Other tools** remain available through Cmd+Shift+P under **Toggle Lazygit** and **Toggle OpenSpec browser**. Remote sessions use the previous Lazygit and OpenSpec CLI actions.

To add a plugin, implement [Plugin](../config/rex/workstation/rex-sidebar/core.mts) in `plugins/<name>.mts` and register it in the `plugins` array in [app.mts](../config/rex/workstation/rex-sidebar/app.mts). Use a lowercase alphabetic ID and stable row IDs. Keep `load` and `preview` read-only because they run on refresh. Return a `toggle` callback for changes triggered by Space. Test a plugin from a project directory with `node ~/.config/rex/workstation/rex-sidebar/app.mts openspec`.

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

Run `bash tests/rex.sh` with LuaJIT or Lua installed. It uses a temporary home and tests config loading, backups, repeated linking, navigation and routing. Run `node --test tests/rex-sidebar.mts` with Node 24 to test the plugins in disposable repositories. Run `bash scripts/mac/checkhealth.sh` after deployment to verify the links.

To roll back, close tool panes, stop the optional tracker if enabled, unlink only the managed `init.lua` and `workstation` symlinks, and restore any originals from the timestamped backup. Reload from Rex's command palette. Mac appearance settings persist independently and can be changed in Settings.
