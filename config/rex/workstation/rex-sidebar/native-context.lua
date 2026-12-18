-- Follow the focused terminal of the session that opened the native panel.
local view = assert(rex.session.view{})
for _, window in ipairs(view.windows) do
  if window.window_id == view.active_window_id then
    for _, layer in ipairs(window.layers) do
      for _, block in ipairs(layer.blocks) do
        if block.block_id == window.focused_block_id and block.host_id == rex.args.host
            and block.creator_name == "com.superlogical.terminal" then
          local proc = rex.block.call(block.creator_name, "process", { block_id = block.block_id })
          return proc and ((proc.foreground and proc.foreground.cwd) or (proc.child and proc.child.cwd)) or false
        end
      end
    end
  end
end
return false
