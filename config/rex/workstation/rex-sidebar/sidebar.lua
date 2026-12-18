-- A block label is the shared tab selection. Never simulate key presses in a shell.
local M = {}
local prefix = "ws-sidebar-"

function M.toggle(ctx, name, tools)
  local view = assert(rex.session.view{})
  local window
  for _, item in ipairs(view.windows) do
    if item.window_id == view.active_window_id then window = item end
  end
  local tiled = assert(window and window.layers[1], "No tiled window")
  for _, block in ipairs(tiled.blocks) do
    local active = (block.label or ""):match("^ws%-sidebar%-(%a+)$")
    if active then
      local hide = active == name
      assert(rex.session.set_block_label{
        block_id = block.block_id, label = prefix .. (hide and "hide" or name),
      })
      if not hide then return rex.session.focus_block{ block_id = block.block_id } end
      return
    end
  end

  local node
  for _, path in ipairs({ "/opt/homebrew/opt/node@24/bin/node", "/usr/local/opt/node@24/bin/node" }) do
    if tools.exists(path) then node = path; break end
  end
  node = node or tools.find("node")
  if not node or not tools.rex_bin then error("Rex Sidebar requires Node 24 and the Rex CLI", 0) end
  local native = tools.root .. "/bin/rex-sidebar"
  if tools.exists(native) and rex.exec and rex.exec.start then
    for _, block in ipairs(tiled.blocks) do
      if block.block_id == ctx.block_id and block.host_id then
        local handle, err = rex.exec.start({
          node, tools.config .. "/workstation/rex-sidebar/native.mts", native, tools.rex_bin,
          name, view.session_id, block.host_id,
        }, { detach = true, cwd = "/", env = {
          PATH = "/opt/homebrew/bin:/usr/local/bin:" .. (os.getenv("PATH") or "/usr/bin:/bin"),
        } })
        if not handle then error(err, 0) end
        return
      end
    end
  end
  local proc = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
  local cwd = proc and ((proc.foreground and proc.foreground.cwd) or (proc.child and proc.child.cwd))
  if not cwd then error("Open the sidebar from a terminal with a working directory", 0) end
  local root = tiled.layout
  local result = assert(rex.session.new_split{
    anchor_id = root.block_id or root.split.split_id, direction = "horizontal",
    side = "after", ratio = 0.66, focus = true,
    layout = rex.layout.block{
      flavor = "com.superlogical.terminal.shell", label = prefix .. name,
      options = {
        command = { node, tools.config .. "/workstation/rex-sidebar/app.mts", name, tools.rex_bin, ctx.block_id },
        cwd = cwd, shell = "none", login = false,
        path_prepend = { "/opt/homebrew/bin", "/usr/local/bin" },
      },
    },
  })
  if window.tiled_zoomed_block_id then
    assert(rex.session.zoom_block{ window_id = window.window_id, zoom = false })
  end
  return result
end

return M
