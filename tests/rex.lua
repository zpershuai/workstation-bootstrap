-- Run via bash tests/rex.sh with an empty HOME. No browser or app is launched.
package.path = "config/rex/?.lua;" .. package.path
local actions, bindings, calls = {}, {}, {}
rex = {
  action = function(a) assert(not actions[a.name]); actions[a.name] = a.run end,
  bind = function(key, action, args)
    assert(not bindings[key], "duplicate binding " .. key)
    bindings[key] = { action, args }
  end,
  block = {}, session = {}, layout = { block = function(b) return { block = b } end },
  client = { queue = function(name, args) calls[#calls + 1] = { name, args } end },
}
local tools = require("workstation.tools")
tools.leaf = "/test/leaf"
dofile("config/rex/init.lua")
assert(bindings["ctrl+q>p"][1] == "client.tab.previous")
assert(bindings["ctrl+q>t"][1] == "client.sidebar.toggle")
assert(bindings["ctrl+q>z"][1] == "pane.zoom")
assert(bindings["ctrl+q>s"][1] == "session.switch")
assert(bindings["ctrl+q>e"][1] == "client.sidebar.activity.toggle")
assert(bindings["cmd+."][1] == "client.sidebar.activity.toggle")
assert(not bindings["ctrl+q>shift+a"] and not bindings["ctrl+q>shift+i"])
assert(bindings["ctrl+q>a"][1] == "pane.send_key")
assert(bindings["cmd+b"][1] == "client.sidebar.toggle")
assert(bindings["ctrl+q>0"][2].index == 10)
assert(not bindings["ctrl+b"])
for _, binding in pairs(bindings) do
  if type(binding[1]) == "string" and binding[1]:match("^ws_") then assert(actions[binding[1]]) end
end

local context = { block_id = "agent" }
local focused, program, edge, zoomed = "agent", "fish", false, false
function rex.block.call(_, method, args)
  assert(method == "process" and args.block_id == context.block_id)
  return { foreground = { name = program, cwd = "/project dir" } }
end
function rex.session.view()
  return { active_window_id = "tab", windows = { {
    window_id = "tab", focused_block_id = focused, zoomed_block_id = zoomed,
  } } }
end
function rex.session.focus_direction(args)
  assert(not args.wrap and not zoomed and program == "fish")
  if not edge then focused = focused == args.direction and "farther" or args.direction end
end
for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  local move = bindings["ctrl+" .. key][1]
  program = "nvim"
  assert(move(context) == false)
  program = "fish"
  edge = true
  assert(move(context) == (key == "l"))
  edge, zoomed = false, true
  assert(move(context) == (key == "l"))
  zoomed = false
  assert(move(context) and focused == direction)
end

local focus_from_pane = actions.ws_focus_from_pane
focused = context.block_id
focus_from_pane(context, { direction = "down" })
assert(focused == "down")
focus_from_pane(context, { direction = "down" })
assert(focused == "down", "stale input moved focus again")
focused, zoomed = context.block_id, true
focus_from_pane(context, { direction = "down" })
assert(focused == context.block_id, "keyboard fallback moved a zoomed pane")

local split, chrome, split_error, zoom_error
do
  local old_bin, old_find = tools.rex_bin, tools.find
  tools.rex_bin = "/test/rex"
  tools.find = function(name) assert(name == "node"); return "/test/node" end
  local tiled = { layout = { split = { split_id = "root" } }, blocks = {} }
  local view = rex.session.view
  function rex.session.view()
    return { active_window_id = "tab", windows = { { window_id = "tab", layers = { tiled } } } }
  end
  function rex.session.new_split(args)
    assert(args.anchor_id == "root" and args.side == "after" and args.ratio == 0.66)
    local block = args.layout.block
    assert(block.options.command[2]:match("rex%-sidebar/app.mts$"))
    assert(block.options.cwd == "/project dir" and block.options.command[3] == "changes")
    assert(#tiled.blocks == 0)
    tiled.blocks[1] = { block_id = "sidebar", label = block.label }
    return { block_ids = { "sidebar" } }
  end
  function rex.session.set_block_label(args)
    assert(args.block_id == "sidebar")
    tiled.blocks[1].label = args.label
    return {}
  end
  function rex.session.focus_block(args) assert(args.block_id == "sidebar") end
  actions[bindings["ctrl+q>g"][1]](context)
  assert(tiled.blocks[1].label == "ws-sidebar-changes")
  actions[bindings["ctrl+q>o"][1]](context)
  assert(tiled.blocks[1].label == "ws-sidebar-openspec")
  actions.ws_openspec(context)
  assert(tiled.blocks[1].label == "ws-sidebar-hide")
  assert(actions.ws_changes_tool and actions.ws_openspec_tool)
  tiled.blocks = { { block_id = "agent", host_id = "mac" } }
  local old_exists = tools.exists
  tools.exists = function(path) return path == tools.root .. "/bin/rex-sidebar" end
  local launched
  rex.exec = { start = function(argv, options)
    assert(options.detach and argv[2]:match("rex%-sidebar/native.mts$"))
    assert(argv[6] == "local-session" and argv[7] == "mac")
    launched = argv[5]
    return {}
  end }
  function rex.session.view()
    return { session_id = "local-session", active_window_id = "tab",
      windows = { { window_id = "tab", layers = { tiled } } } }
  end
  actions[bindings["ctrl+q>g"][1]](context)
  assert(launched == "changes")
  actions[bindings["ctrl+q>o"][1]](context)
  assert(launched == "openspec")
  rex.exec = nil
  tools.exists = old_exists
  rex.session.view = view
  tools.rex_bin, tools.find = old_bin, old_find
end
local window = { window_id = "tab", focused_block_id = context.block_id }
function rex.session.view()
  return { active_window_id = window.window_id, windows = { window } }
end
function rex.session.new_split(args)
  if split_error then return nil, split_error end
  split = args
  return { anchor_id = args.anchor_id, block_ids = { "browser" } }
end
function rex.session.zoom_block(args)
  assert(args.window_id == window.window_id and not args.block_id and args.zoom == false)
  assert(window.tiled_zoomed_block_id == window.focused_block_id)
  if zoom_error then return nil, zoom_error end
  window.tiled_zoomed_block_id = nil
  return { zoomed = false }
end
function rex.exec(args) chrome = args; return { ok = true } end
local function open(url)
  split, chrome = nil, nil
  return actions.ws_browser(context, { url = url })
end
local trusted = "https://DMS.alibaba-inc.com.:443/path?q=x&y=1"
window.tiled_zoomed_block_id = context.block_id
open(trusted)
assert(not split and chrome[3] == "Google Chrome" and chrome[4] == trusted)
assert(window.tiled_zoomed_block_id == context.block_id)
split_error = "split rejected"
local ok, err = pcall(open, "3000")
assert(not ok and err == split_error and window.tiled_zoomed_block_id == context.block_id)
split_error = nil
zoom_error = "zoom rejected"
ok, err = pcall(open, "3000")
assert(not ok and err:find("Leaf opened", 1, true) and err:find(zoom_error, 1, true))
zoom_error = nil
local opened = open("https://other.dms.alibaba-inc.com/")
assert(opened.block_ids[1] == "browser" and not window.tiled_zoomed_block_id)
assert(not chrome and split.ratio == 0.25 and not split.focus and split.side == "after")
assert(split.anchor_id == "agent" and split.layout.block.options.command[1] == tools.leaf)
open("3000")
assert(split.layout.block.options.command[3] == "--webkit")
assert(split.layout.block.options.command[4] == "http://localhost:3000")
local leaf = tools.leaf
tools.leaf = nil
assert(not pcall(open, "3000"))
tools.leaf = leaf
assert(not pcall(open, "https://dms.alibaba-inc.com@elsewhere.example/"))
assert(not pcall(open, "file:///etc/passwd"))
actions.ws_appearance(context)
assert(calls[3][2].value == 16 and calls[4][2].value == false)
local appearance = {}
for _, call in ipairs(calls) do appearance[call[1]] = call[2].value end
assert(appearance["client.setting.interface.appearance.tint"] == false)
assert(appearance["client.setting.interface.active_panes.active_border_color"] == "accent")
assert(appearance["client.setting.interface.active_panes.active_border_opacity"] == 70)
assert(appearance["client.setting.interface.active_panes.active_border_animation"] == "move")
assert(appearance["client.setting.interface.active_panes.active_border"] == true)

do
  assert(bindings["cmd+n"][1] == "ws_new_session")
  local create = actions.ws_new_session
  local labels, choice, name = {}, nil, "Project A"
  local prompts, inputs, created = 0, 0, 0
  local first, destination = "This Mac", "This Mac"
  local old_bin, old_exec, old_json = tools.rex_bin, rex.exec, rex.json
  tools.rex_bin = "/test/rex"
  rex.servers = function() return labels end
  rex.ui = {
    pick = function(prompt)
      prompts = prompts + 1
      assert(prompt.items[1].detail == "Current" and prompt.items[1].title == first)
      assert(#prompt.items == #labels + 1)
      for _, item in ipairs(prompt.items) do
        if item.title == choice then return item.id end
      end
      return nil, "cancelled"
    end,
    input = function(prompt)
      inputs = inputs + 1
      assert(prompt.title == "Workspace name · " .. destination)
      return name
    end,
  }
  local function check_request(request)
    assert(request.label == "Project A")
    assert(request.initial_windows[1].layout.block.flavor == "com.superlogical.terminal.shell")
  end
  local function route(host)
    return function(method, request)
      assert(method == "session.create" and host == destination)
      check_request(request)
      if host == "offline" then return nil, "Host unreachable" end
      created = created + 1
      return { session_id = "session:" .. host }
    end
  end
  rex.call = route(first)
  rex.server = function(host) return { call = route(host) } end
  local function check_created(ctx, count)
    create(ctx)
    assert(created == count and calls[#calls][1] == "session.select")
    assert(calls[#calls][2].session_id == "session:" .. destination)
  end
  check_created({}, 1)
  assert(prompts == 0 and inputs == 1)
  labels = { "offline", "mini" }
  create({})
  assert(inputs == 1 and created == 1)
  choice, destination, name = "mini", "mini", nil
  create({})
  name = "   "
  create({})
  assert(created == 1)
  name = "Project A"
  check_created({}, 2)
  local before = #calls
  choice, destination = "offline", "offline"
  local ok, err = pcall(create, {})
  assert(not ok and tostring(err):match("Host unreachable") and #calls == before)
  first, choice, destination = "mini", "mini", "mini"
  rex.call = route(first)
  check_created({ server = first }, 3)
  choice, destination = "This Mac", "This Mac"
  rex.json = {
    encode = function(request) check_request(request); return "payload" end,
    decode = function(s) assert(s == "reply"); return { session_id = "session:This Mac" } end,
  }
  rex.exec = function(argv, opts)
    assert(argv[1] == "/test/rex" and argv[5] == "session.create" and argv[6] == "payload")
    assert(opts.env.REX_SERVER == false and opts.env.REX_BLOCK == false)
    created = created + 1
    return { ok = true, stdout = "reply" }
  end
  check_created({ server = first }, 4)
  tools.rex_bin, rex.exec, rex.json = old_bin, old_exec, old_json
  rex.servers, rex.server = nil, nil
end

local picked, requested, editor, expected = nil, nil, "Editor", "2 · Editor"
rex.session.view = function(args)
  assert(args.session_id == "work")
  return { label = "Project A", active_window_id = "w1", windows = {
    { window_id = "w1", label = "Build" }, { window_id = "w2", label = editor },
  } }
end
rex.ui = { pick = function(prompt)
  assert(prompt.title == "Tabs · Project A" and #prompt.items == 2)
  assert(prompt.items[1].detail == "Current" and prompt.items[2].title == expected)
  return picked
end }
rex.session.focus_window = function(args) requested = args; return {} end
picked = "w2"
actions.ws_tabs({ session_id = "work" })
assert(requested.session_id == "work" and requested.window_id == "w2")
requested, picked = nil, "w1"
actions.ws_tabs({ session_id = "work" })
assert(requested.window_id == "w1")
requested, picked = nil, nil
actions.ws_tabs({ session_id = "work" })
assert(not requested)
tools.tab_numbers, editor = "/test/tab-numbers/init.lua", "2: Editor"
local real_open = io.open
rex.call = function(method) assert(method == "server.status"); return { host_id = "test-host" } end
rex.json = { decode = function()
  return { sessions = { work = { w2 = { original = "Editor", applied = "3: Editor" } } } }
end }
io.open = function(path)
  assert(path:match("/rex/tab%-numbers/test%-host%-local%.json$"))
  return { read = function() return "state" end, close = function() end }
end
expected = "2 · 2: Editor"
actions.ws_tabs({ session_id = "work" })
editor, expected = "3: Editor", "2 · Editor"
actions.ws_tabs({ session_id = "work" })
io.open, tools.tab_numbers = real_open, nil

local sessions = { { label = "alpha", session_id = "s" }, { label = "beta", session_id = "b" } }

local records = {
  first = { { app = "codex", state = "working" } },
  waiting = { { effective_app = "omp", state = "blocked" } },
  build = { { app = "cargo", state = "blocked" } },
  exited = { { app = "codex", state = "done" }, { app = "omp", state = "error" } },
  ["no-status"] = { { app = "codex", state = "done" } },
}
local terminal = "com.superlogical.terminal"
local function view(id, ...)
  local blocks = {}
  for _, name in ipairs({...}) do blocks[#blocks + 1] = { block_id = name, creator_name = terminal } end
  return { windows = { { window_id = id, layers = { { blocks = blocks } } } } }
end
local views = { s = view("tab-s", "first", "build", "exited"), b = view("tab-b", "waiting", "no-status") }
local foreground = { waiting = "omp", ["no-status"] = "codex" }
rex.call = function(name, args)
  if name == "session.list" then return { sessions = sessions } end
  if name == "session.attach" then return { view = views[args.session_id] } end
  assert(name == "block.method")
  if args.method == "program_status" then return { records = records[args.block_id] or {} } end
  assert(args.method == "process")
  return { foreground = { name = foreground[args.block_id] or "fish" } }
end
local focused
rex.session.focus_block = function(args) focused = args; return {} end
local function cycle(block, step, wanted, session)
  focused = nil
  actions.ws_agents({ session_id = session or "s", block_id = block }, { step = step })
  assert(focused.block_id == wanted)
end
cycle("first", 1, "waiting")
assert(calls[#calls][1] == "session.select" and calls[#calls][2].window_id == "tab-b")
cycle("waiting", -1, "first", "b")
cycle("no-status", 1, "first", "b")
cycle("shell", -1, "no-status")
actions.ws_agents({ session_id = "s", block_id = "first" }, { waiting = true })
assert(focused.block_id == "waiting")
records.waiting = { { state = "blocked" } }
focused = nil
actions.ws_agents({ session_id = "s", block_id = "first" }, { waiting = true })
assert(focused.block_id == "waiting")
records.waiting[1].app = "cargo"
focused = nil
local before = #calls
actions.ws_agents({ session_id = "s", block_id = "first" }, { waiting = true })
assert(not focused and #calls == before)
records.waiting[1].state = "idle"
actions.ws_agents({ session_id = "s", block_id = "first" }, { waiting = true })
assert(not focused and #calls == before)
