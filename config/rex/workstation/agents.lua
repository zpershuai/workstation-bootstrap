local agents = {
  omp = true, qwenomp = true, chinaomp = true, codex = true, claude = true,
  ["claude-code"] = true, pi = true, opencode = true, agy = true, gemini = true,
}

local function is_agent(session_id, block_id, waiting)
  local args = { session_id = session_id, block_id = block_id, method = "program_status" }
  local status = rex.call("block.method", args)
  local unattributed_blocked
  for _, record in ipairs(status and status.records or {}) do
    local app = (record.effective_app or record.app or ""):lower()
    local state = record.state
    if state == "blocked" then
      if agents[app] then return true end
      if app == "" then unattributed_blocked = true end
    elseif not waiting and agents[app] and (state == "working" or state == "idle") then
      return true
    end
  end
  if waiting and not unattributed_blocked then return false end
  -- Done/error can outlive the agent; use the live process for those and unstated identities.
  args.method = "process"
  local process = rex.call("block.method", args)
  local foreground = process and process.foreground
  return foreground and agents[(foreground.name or ""):lower()]
end

local function collect(ctx, waiting)
  local rows = {}
  local function add(view, session_id)
    for _, window in ipairs(view.windows or {}) do
      for _, layer in ipairs(window.layers or {}) do
        for _, block in ipairs(layer.blocks or {}) do
          if block.creator_name == "com.superlogical.terminal" and is_agent(session_id, block.block_id, waiting) then
            rows[#rows + 1] = { session_id = session_id, window_id = window.window_id, block_id = block.block_id }
          end
        end
      end
    end
  end
  if ctx.server then
    add(assert(rex.session.view{ session_id = ctx.session_id }), ctx.session_id)
  else
    for _, session in ipairs(assert(rex.call("session.list", {})).sessions) do
      local attached = rex.call("session.attach", { session_id = session.session_id })
      if attached then add(attached.view, session.session_id) end
    end
  end
  return rows
end

return function(ctx, args)
  local rows = collect(ctx, args.waiting)
  if #rows == 0 then
    if args.waiting then return end
    return rex.client.queue("client.sidebar.activity.toggle")
  end
  local step = args.step and args.step < 0 and -1 or 1
  local current = step > 0 and 0 or 1
  for i, row in ipairs(rows) do
    if row.block_id == ctx.block_id then current = i; break end
  end
  local next_agent = rows[(current - 1 + step) % #rows + 1]
  if next_agent.block_id == ctx.block_id then return end
  local focused, err = rex.session.focus_block{ session_id = next_agent.session_id, block_id = next_agent.block_id }
  if not focused then return nil, err end
  if next_agent.session_id ~= ctx.session_id then
    rex.client.queue("session.select", { session_id = next_agent.session_id, window_id = next_agent.window_id })
  end
end
