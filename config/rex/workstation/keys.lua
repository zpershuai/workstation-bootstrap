-- Herdr Desktop main-agent-ids. Leave Ctrl+B free for nested tmux.
local function prefix(key, action, args)
  rex.bind("ctrl+q>" .. key, action, args or {})
end
prefix("c", "client.tab.new")
prefix("v", "pane.split.right")
prefix("b", "pane.split.down")
prefix("shift+5", "pane.split.right")
prefix("shift+'", "pane.split.down")
prefix("[", "pane.copy_mode.enter")
prefix("s", "session.switch")
prefix("tab", "ws_tabs")
prefix("u", "com.superlogical.terminal.clear")
prefix("a", "pane.send_key", { key = "ctrl+q" })
prefix("ctrl+q", "pane.send_key", { key = "ctrl+q" })
prefix("x", "client.close")
prefix("n", "client.tab.next")
prefix("p", "client.tab.previous")
prefix("z", "pane.zoom")
prefix("shift+j", "session.next")
prefix("shift+k", "session.previous")
local directions = { h = "left", j = "down", k = "up", l = "right" }
for key, dir in pairs(directions) do
  prefix(key, "pane.focus", { direction = dir, wrap = false })
  prefix(dir, "pane.focus", { direction = dir, wrap = false })
end
for n = 1, 10 do
  prefix(tostring(n % 10), "client.tab.goto", { index = n })
end
rex.bind("cmd+shift+left", "client.navigate.back")
rex.bind("cmd+shift+right", "client.navigate.forward")
rex.bind("cmd+shift+up", "client.prompt.previous")
rex.bind("cmd+shift+down", "client.prompt.next")
rex.bind("cmd+b", "client.sidebar.toggle")
rex.bind("cmd+d", "pane.split.right")
rex.bind("cmd+shift+d", "pane.split.down")
rex.bind("cmd+shift+enter", "pane.zoom")
rex.bind("cmd+shift+w", "pane.close")
rex.bind("cmd+t", "client.tab.new")
rex.bind("cmd+w", "client.tab.close")
rex.bind("cmd+c", "pane.copy")
rex.bind("cmd+v", "pane.paste")
rex.bind("cmd+f", "client.find.open")
rex.bind("cmd+a", "pane.select_all")
rex.bind("cmd+shift+p", "client.palette.toggle")
rex.bind("f2", "client.tab.rename")
rex.bind("shift+f2", "session.rename")
for n = 1, 9 do
  rex.bind("cmd+" .. n, "client.tab.goto", { index = n })
end
prefix("t", "client.sidebar.toggle")
prefix("e", "client.sidebar.activity.toggle")
rex.bind("cmd+.", "client.sidebar.activity.toggle")
prefix("shift+r", "ws_agents", { waiting = true })
prefix("r", "client.quick_terminal.toggle")
prefix("f", "ws_files")
-- One right sidebar with Git and OpenSpec tabs; without it, open the standalone tools.
local sidebar = require("workstation.sidebar").loaded
prefix("g", sidebar and "rex_sidebar_git" or "ws_changes_tool")
prefix("shift+g", "ws_info")
prefix("o", sidebar and "rex_sidebar_openspec" or "ws_openspec_tool")
prefix("shift+o", "ws_spec_window")
prefix("w", "ws_browser")
prefix("shift+/", "ws_help")

rex.bind("cmd+n", "ws_new_session")
rex.bind("cmd+p", "pane.go_to")
rex.bind("cmd+alt+o", "ws_spec_window")
rex.bind("cmd+alt+r", "ws_recovery")
rex.bind("cmd+]", "ws_agents", { step = 1 })
rex.bind("cmd+[", "ws_agents", { step = -1 })
rex.bind("cmd+alt+]", "session.next")
rex.bind("cmd+alt+[", "session.previous")
rex.bind("ctrl+tab", "client.tab.next")
rex.bind("ctrl+shift+tab", "client.tab.previous")
rex.bind("cmd+shift+]", "client.tab.next")
rex.bind("cmd+shift+[", "client.tab.previous")

for n = 1, 9 do
  rex.bind("ctrl+" .. n, "ws_session", { index = n })
end

local navigate = require("workstation.navigate")
for key, direction in pairs(directions) do
  rex.bind("cmd+alt+" .. direction, "pane.focus", { direction = direction, wrap = false })
  rex.bind("ctrl+" .. key, function(ctx)
    return navigate(direction, key, ctx.block_id)
  end)
end
