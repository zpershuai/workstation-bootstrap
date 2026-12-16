local M = {}

-- Share the exact-host policy with Herdr. Never copy login data.
local function chrome_host(host)
  local path = os.getenv("HOME") .. "/.config/leaf/chrome-allowlist.txt"
  local file = io.open(path, "r")
  if not file then return host == "dms.alibaba-inc.com" end
  local found = false
  for line in file:lines() do
    local entry = line:match("^%s*([^#%s]+)")
    if entry and entry:lower():gsub("%.$", "") == host then found = true end
  end
  file:close()
  return found
end

function M.route(url)
  url = url:match("^%s*(.-)%s*$")
  if url == "" then return "pane" end
  if url:match("^%d+$") then url = "http://localhost:" .. url end
  if not url:find("://", 1, true) then
    local local_site = url:match("^localhost[:/]") or url == "localhost" or url:match("^127%.")
    url = (local_site and "http://" or "https://") .. url
  end
  local authority = url:lower():match("^https?://([^/?#]+)")
  if not authority or url:find("[%s%c]") or url:find("\\", 1, true) then
    error("Enter an HTTP(S) URL, hostname or local port", 0)
  end
  local host = authority:gsub(":%d+$", ""):gsub("%.$", "")
  if not host:match("^[%w._%-]+$") and not host:match("^%[[%x:]+%]$") then
    error("Invalid host or unsupported URL credentials", 0)
  end
  return chrome_host(host) and "chrome" or "pane", url
end

function M.open(ctx, args, tools)
  local input = args.url or rex.ui.input{ title = "Browser", placeholder = "URL or localhost port" }
  if not input then return end
  local route, url = M.route(input)
  if route == "chrome" then
    local result, err = rex.exec({ "/usr/bin/open", "-a", "Google Chrome", url })
    if not result or not result.ok then
      error(err or (result and result.stderr) or "Unable to start Google Chrome", 0)
    end
    return
  end

  local command
  if ctx.server then
    command = { "leaf", "browser", "--webkit" }
  elseif tools.leaf then
    command = { tools.leaf, "browser", "--webkit" }
  else
    error("Install Leaf first", 0)
  end
  if url then command[#command + 1] = url end
  local split, split_err = rex.session.new_split{
    anchor_id = ctx.block_id, direction = "horizontal", side = "after",
    ratio = 0.25, focus = false,
    layout = rex.layout.block{
      flavor = "com.superlogical.terminal.shell", label = "browser",
      options = { command = command },
    },
  }
  if not split then return nil, split_err end

  -- A background split does not clear the focused pane's zoom on its own.
  local view, view_err = rex.session.view{}
  if not view then return nil, "Leaf opened, but Rex couldn't check the pane layout: " .. view_err end
  for _, window in ipairs(view.windows or {}) do
    if window.window_id == view.active_window_id and window.focused_block_id == split.anchor_id
        and (window.tiled_zoomed_block_id == split.anchor_id or window.zoomed_block_id == split.anchor_id) then
      local _, zoom_err = rex.session.zoom_block{ window_id = window.window_id, zoom = false }
      if zoom_err then return nil, "Leaf opened, but Rex couldn't exit pane zoom: " .. zoom_err end
      break
    end
  end
  return split
end

return M
