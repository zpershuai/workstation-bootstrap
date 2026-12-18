local tools = require("workstation.tools")
local browser = require("workstation.browser")
local shell = "com.superlogical.terminal.shell"
local function action(name, title, run, args)
  rex.action{
    name = "ws_" .. name, title = title, category = "Workstation",
    args = args, run = function(ctx, input)
      local result, err = run(ctx, input or {})
      if err then error(err, 0) end
      return result
    end,
  }
end

local function select_session(session)
  rex.client.queue("session.select", { session_id = session.session_id })
end

local function workspace_host(current)
  local items = { { id = "local", title = "This Mac" } }
  local hosts = { ["local"] = items[1] }
  local function add(label)
    local id = "host:" .. label
    if hosts[id] then return end
    local item = { id = id, title = label }
    hosts[id] = item
    table.insert(items, label == current and 1 or #items + 1, item)
  end
  if current then add(current) end
  for _, label in ipairs(rex.servers() or {}) do add(label) end
  if #items == 1 then return items[1] end
  items[1].detail = "Current"
  local id, reason, detail = rex.ui.pick{
    title = "New workspace · Choose host", placeholder = "Search hosts", items = items,
  }
  if not id and reason and reason ~= "cancelled" then return nil, detail or reason end
  return hosts[id]
end

local function create_workspace(host, current, request)
  if (host.id == "local" and not current) or (host.id ~= "local" and host.title == current) then
    return rex.call("session.create", request)
  end
  if host.id ~= "local" then
    return rex.server(host.title).call("session.create", request)
  end
  -- From a remote pane rex.call targets that pane's server. Run the local CLI
  -- without inherited routing so "This Mac" always means the Mac running Rex.
  if not tools.rex_bin then return nil, "Local Rex CLI not found" end
  local result, err = rex.exec({
    tools.rex_bin, "--autostart=false", "api", "call", "session.create", rex.json.encode(request),
  }, { env = { REX_SERVER = false, REX_SESSION = false, REX_BLOCK = false, REX_CLIENT = false } })
  if not result then return nil, err end
  if not result.ok then return nil, result.stderr end
  return rex.json.decode(result.stdout)
end

action("new_session", "New named workspace on host", function(ctx)
  local host, err = workspace_host(ctx.server)
  if not host then return nil, err end
  local name, reason, detail = rex.ui.input{ title = "Workspace name · " .. host.title }
  if not name and reason and reason ~= "cancelled" then return nil, detail or reason end
  if not name or not name:find("%S") then return end
  local session, failure = create_workspace(host, ctx.server, {
    label = name, initial_windows = { { layout = rex.layout.block{ flavor = shell } } },
  })
  if not session then return nil, failure end
  select_session(session)
end)

action("session", "Go to workspace by number", function(_, input)
  local list = assert(rex.call("session.list", {}))
  local session = list.sessions[input.index]
  if session then select_session(session) end
end, { index = "integer" })

action("browser", "Open browser beside agent or use trusted Chrome", function(ctx, input)
  return browser.open(ctx, input, tools)
end, { url = "string?" })

action("appearance", "Apply Herdr font and dark appearance", function()
  local queue = rex.client.queue
  queue("client.appearance.switch_mode", { mode = "dark" })
  queue("client.setting.terminal.typography.font", { value = "SauceCodeProNerdFontCompleteNerdFont Nerd Font" })
  queue("client.setting.terminal.typography.size", { value = 16 })
  queue("client.setting.terminal.advanced_fonts.ligatures", { value = false })
  queue("client.setting.terminal.selection.copy_on_select", { value = false })
  -- Charcoal Atelier's blue is grey and its accent is orange. Use the Mac accent.
  queue("client.setting.interface.appearance.tint", { value = false })
  queue("client.setting.interface.active_panes.active_border_color", { value = "accent" })
  queue("client.setting.interface.active_panes.active_border_opacity", { value = 70 })
  queue("client.setting.interface.active_panes.active_border_animation", { value = "move" })
  queue("client.setting.interface.active_panes.active_border", { value = true })
end)

local function numbered_tabs(session_id)
  local status = rex.call("server.status", {})
  local host = status and status.host_id
  local scope = os.getenv("REX_TAB_NUMBERS_SCOPE") or "local"
  if not host or not host:match("^[%w_-]+$") or not scope:match("^[%w_-]+$") then return end
  local state_home = os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state"
  local file = io.open(state_home .. "/rex/tab-numbers/" .. host .. "-" .. scope .. ".json", "r")
  if not file then return end
  local text = file:read("*a")
  file:close()
  local state = text and rex.json.decode(text)
  return state and state.sessions and state.sessions[session_id]
end

action("tabs", "Find tab in current session", function(ctx)
  local view, err = rex.session.view{ session_id = ctx.session_id }
  if not view then return nil, err end
  local numbered = tools.tab_numbers and not ctx.server and numbered_tabs(view.session_id or ctx.session_id)
  local items = {}
  for index, window in ipairs(view.windows) do
    local title = window.label
    local record = numbered and numbered[window.window_id]
    if record and title ~= record.original and (title == record.applied or title == record.pending) then
      title = title:gsub("^%d+: ", "", 1)
    end
    if title == "Window " .. window.window_id:sub(-8) and window.focused_block_id then
      local terminal = rex.block.call("com.superlogical.terminal", "title", { block_id = window.focused_block_id })
      if terminal and terminal.title and terminal.title ~= "" then title = terminal.title end
    end
    items[index] = {
      id = window.window_id, title = index .. " · " .. title, icon = "terminal",
      detail = window.window_id == view.active_window_id and "Current" or nil,
    }
  end
  if #items == 0 then return end
  local window, reason, detail = rex.ui.pick{
    title = "Tabs · " .. view.label, placeholder = "Search tabs in this session", items = items,
  }
  if window then
    return rex.session.focus_window{ session_id = ctx.session_id, window_id = window }
  end
  if reason and reason ~= "cancelled" then return nil, detail or reason end
end)

action("agents", "Jump to a coding agent", require("workstation.agents"), { step = "integer?", waiting = "boolean?" })

action("recovery", "Preview agent recovery", function()
  if not tools.exists(tools.root .. "/rex-resurrect/resurrect.lua") then
    error("Install the optional tracker with bash scripts/mac/31_rex.sh --tracker", 0)
  end
  local result, err = rex.invoke("resurrect_restore", { dry = true })
  if err then error(err, 0) end
  local items = {}
  for _, entry in ipairs(result or {}) do
    items[#items + 1] = {
      id = entry.block_id, title = entry.agent .. " · " .. entry.result,
      subtitle = entry.reason or entry.rex_session or entry.block_id,
    }
  end
  if #items == 0 then items = { "No tracked agents" } end
  rex.ui.pick{ title = "Recovery preview", items = items }
end)

local sidebar = require("workstation.rex-sidebar.sidebar")
local panels = {
  files = { title = "Files (Milo)", tool = "milo", arg = "outline", env = { MILO_TELEMETRY = "0" }, ratio = 0.66 },
  changes = { title = "Git changes", tool = "lazygit", ratio = 0.48 },
  info = { title = "Repository overview", tool = "rex-info", arg = "ui", ratio = 0.67 },
  openspec = { title = "OpenSpec", ratio = 0.55 },
}

local function make_panel(ctx, spec, label)
  local command
  local env = spec.env
  if spec.tool then
    local bin = ctx.server and spec.tool or tools.find(spec.tool)
    if spec.tool == "rex-info" and not ctx.server then
      local path = tools.root .. "/node_modules/.bin/rex-info"
      if tools.exists(path) then bin = path end
    end
    if spec.tool == "milo" and not ctx.server and tools.leaf then
      local with_leaf = tools.root .. "/bin/milo-leaf"
      if tools.exists(with_leaf) then
        bin = with_leaf
        env = { MILO_TELEMETRY = "0", MILO_LEAF = tools.leaf }
      end
    end
    if not bin then error("Missing " .. spec.tool, 0) end
    command = { bin }
    command[2] = spec.arg
  elseif ctx.server then
    command = { "openspec", "view" }
  else
    command = { "/bin/bash", tools.config .. "/workstation/openspec.sh" }
  end
  if not ctx.server then
    local path = os.getenv("HOME") .. "/.local/bin:/opt/homebrew/bin:/usr/local/bin:"
    table.insert(command, 1, "PATH=" .. path .. (os.getenv("PATH") or "/usr/bin:/bin"))
    table.insert(command, 1, "/usr/bin/env")
  end
  local p = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
  local process = p and (p.foreground or p.child)
  return rex.layout.block{
    flavor = shell, label = label,
    options = { command = command, cwd = process and process.cwd, env = env },
  }
end

-- One tool slot per tab. Hiding a panel preserves its process and selection.
local function toggle(ctx, name, spec)
  local view = assert(rex.session.view{})
  local label = "ws-" .. name .. "-" .. view.active_window_id
  local blocks = assert(rex.session.list_blocks{})
  local hidden, visible, count = nil, nil, 0
  for _, block in ipairs(blocks.blocks) do
    if block.label == label and block.placement == "detached" then hidden = block end
    if block.window_id == view.active_window_id then
      count = count + 1
      local tool, tab = (block.label or ""):match("^ws%-(%a+)%-(.+)$")
      if panels[tool] and tab == view.active_window_id then visible = block end
    end
  end
  if visible and visible.label == label then
    if count == 1 then error("Keep a terminal open before hiding the last pane", 0) end
    return rex.session.detach_block{ block_id = visible.block_id }
  end

  -- Place the replacement first so a missing tool leaves the old panel intact.
  local anchor = visible and visible.block_id or ctx.block_id
  local next_id
  if hidden then
    assert(rex.session.move_block{
      block_id = hidden.block_id, anchor_block_id = anchor,
      direction = "horizontal", side = "after", ratio = spec.ratio,
    })
    next_id = hidden.block_id
  else
    local result = assert(rex.session.new_split{
      anchor_id = anchor, direction = "horizontal", side = "after",
      ratio = spec.ratio, focus = true, layout = make_panel(ctx, spec, label),
    })
    next_id = result.block_ids[1]
  end
  if visible then assert(rex.session.detach_block{ block_id = visible.block_id }) end
  return rex.session.focus_block{ block_id = next_id }
end

for name, spec in pairs(panels) do
  if name == "changes" or name == "openspec" then
    action(name .. "_tool", name == "changes" and "Toggle Lazygit" or "Toggle OpenSpec browser", function(ctx)
      return toggle(ctx, name, spec)
    end)
    action(name, "Sidebar · " .. spec.title, function(ctx)
      if ctx.server then return toggle(ctx, name, spec) end
      return sidebar.toggle(ctx, name, tools)
    end)
  else
    action(name, "Toggle " .. spec.title, function(ctx)
      return toggle(ctx, name, spec)
    end)
  end
end

action("spec_window", "OpenSpec in floating pane", function(ctx)
  return rex.session.new_layer{
    bounds = { 0.08, 0.06, 0.84, 0.88 }, focus = true,
    layout = make_panel(ctx, panels.openspec, "OpenSpec"),
  }
end)

action("help", "Ctrl+Q shortcuts", function()
  rex.ui.pick{
    title = "Ctrl+Q shortcuts",
    items = {
      "c · new tab     n/p · next/previous     1–9/0 · tabs 1–10",
      "v/b · split right/down     x · close pane or tab     z · zoom",
      "h/j/k/l or arrows · focus     [ · copy mode     u · clear",
      "s · sessions on all hosts     Tab · tabs in this session",
      "J/K · next/previous session",
      "t or Cmd+B · toggle sidebar",
      "e or Cmd+. · Rex Activity     R · next waiting agent     Cmd+[/] · previous/next agent",
      "r · quick terminal     w · browser     Cmd+Shift+Up/Down · previous/next shell prompt",
      "f · Milo files     g/o · Changes/OpenSpec sidebar     G · repository     O · OpenSpec window",
      "a or Ctrl+Q · forward Ctrl+Q     Esc · cancel",
    },
  }
end)
