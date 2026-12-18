-- Run by the panel through rex do. Only follow terminals in our own window.
local view = assert(rex.session.view{})
for _, window in ipairs(view.windows) do
  local blocks = window.layers[1].blocks
  local own, target
  for _, item in ipairs(blocks) do
    if item.block_id == rex.block_id then own = item end
  end
  if own then
    local name = (own.label or ""):match("^ws%-sidebar%-(%a+)$")
    if rex.args.select and name ~= "hide" then
      name = rex.args.select
      assert(rex.session.set_block_label{ block_id = rex.block_id, label = "ws-sidebar-" .. name })
    end
    for _, item in ipairs(blocks) do
      if item.block_id ~= rex.block_id and item.host_id == own.host_id
          and item.creator_name == "com.superlogical.terminal" then
        if item.block_id == window.focused_block_id then target = item; break end
        if item.block_id == rex.args.target or not target then target = item end
      end
    end
    local result = { name = name, paused = view.active_window_id ~= window.window_id }
    if target and not result.paused then
      local proc = rex.block.call("com.superlogical.terminal", "process", { block_id = target.block_id })
      result.target = target.block_id
      result.cwd = proc and ((proc.foreground and proc.foreground.cwd) or (proc.child and proc.child.cwd))
    end
    return result
  end
end
return { paused = true }
