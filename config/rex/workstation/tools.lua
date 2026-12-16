local home = os.getenv("HOME")
local root = home .. "/.local/share/rex/workstation"
local function exists(path)
  local file = io.open(path, "r")
  if not file then return false end
  file:close()
  return true
end

local function find(name)
  for _, dir in ipairs({ root .. "/bin", home .. "/.local/bin", home .. "/.cargo/bin",
    "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin" }) do
    if exists(dir .. "/" .. name) then return dir .. "/" .. name end
  end
end

local config = (os.getenv("XDG_CONFIG_HOME") or home .. "/.config") .. "/rex"
local rex_bin = find("rex")
for _, base in ipairs({ "/Applications", home .. "/Applications" }) do
  local path = base .. "/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
  if not rex_bin and exists(path) then rex_bin = path end
end
local tab_numbers = config .. "/extensions/tab-numbers/watcher.lua"
return {
  root = root, config = config, exists = exists, find = find,
  tab_numbers = exists(tab_numbers) and tab_numbers or nil,
  rex_bin = rex_bin,
  leaf = find("leaf"),
}
