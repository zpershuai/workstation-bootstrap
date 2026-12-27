-- Rex 1.1+ loads this module for the sidebar's native block. Rex 1.0 ignores it.
local block = os.getenv("HOME") .. "/.local/share/rex/workstation/rex-sidebar/workspace/lua/block.lua"
local file = io.open(block, "r")
if file then
  file:close()
  dofile(block)
end
