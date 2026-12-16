local tools = require("workstation.tools")
local root = tools.root
local amber = root .. "/amber/amber.lua"
if tools.exists(amber) then
  dofile(amber).setup{
    root = root .. "/plugins",
    lockfile = tools.config .. "/workstation/amber-lock.json",
    plugins = {
      { "DeepanshuMishraa/leaf", main = "leaf", version = "0.21.2", opts = { bin = tools.leaf or "leaf" } },
    },
  }
end

-- Keep the tracker opt-in. Never type resume commands on startup.
local tracker = root .. "/rex-resurrect/resurrect.lua"
if tools.exists(tracker) then
  assert(loadfile(tracker))("resurrect").setup{ auto_restore = false, rex_bin = tools.rex_bin }
end
