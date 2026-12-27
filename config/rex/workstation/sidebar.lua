-- Load the patched HanryYu/rex-sidebar installed by scripts/mac/37_rex_sidebar.sh.
-- Its actions (rex_sidebar_toggle, ...) run on the Rex host that owns the pane.
local tools = require("workstation.tools")
local prefix = tools.root .. "/rex-sidebar"
local M = { prefix = prefix, init = prefix .. "/workspace/lua/init.lua", loaded = false }

if tools.exists(M.init) then
  local python = tools.find("python3")
  if python and tools.rex_bin then
    dofile(M.init)({
      python = python, rex = tools.rex_bin,
      remote_tool = require("workstation.actions"),
      scan_dir = prefix .. "/sources", state_dir = prefix .. "/state",
    })
    M.loaded = true
  else
    rex.log("warn", "Rex Sidebar needs python3 and the Rex CLI")
  end
end

return M
