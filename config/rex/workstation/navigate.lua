local function active_window()
  local view = rex.session.view{}
  if not view then return end
  for _, window in ipairs(view.windows) do
    if window.window_id == view.active_window_id then return window end
  end
end

rex.action{
  name = "ws_focus_from_pane", title = "Focus Rex pane from terminal", category = "Workstation",
  args = { direction = "string" },
  run = function(ctx, args)
    local window = active_window()
    if not window or not ctx.block_id or window.focused_block_id ~= ctx.block_id or
      window.zoomed_block_id or window.tiled_zoomed_block_id then return end
    local _, err = rex.session.focus_direction{ direction = args.direction, wrap = false }
    if err then error(err, 0) end
  end,
}

return function(direction, key, block_id)
  local process = rex.block.call("com.superlogical.terminal", "process", { block_id = block_id })
  local name = process and process.foreground and process.foreground.name or ""
  name = name:lower():gsub("^.*/", ""):gsub("diff$", "")
  if name == "neovim" or name == "view" or name:match("^g?n?vim?x?$") then
    return false
  end

  -- At an edge pass keys back to the program, except Ctrl+L.
  local before = active_window()
  if not before or before.zoomed_block_id or before.tiled_zoomed_block_id then
    return key == "l"
  end
  rex.session.focus_direction{ direction = direction, wrap = false }
  local after = active_window()
  return key == "l" or not after or after.focused_block_id ~= before.focused_block_id
end
