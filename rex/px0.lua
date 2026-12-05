-- px0 for Rex: open px0 in a pane beside the focused one.
--
-- Load it from ~/.config/rex/init.lua:
--
--   dofile(os.getenv("HOME") .. "/Desktop/px0-rex/rex/px0.lua")
--
-- Actions (command palette, category "px0"):
--   px0_review  Start px0 on the focused pane's directory (or args.target,
--               a path or PR URL) in a split on the right, then open it in
--               the browser.
--   px0_open    Open the browser on the px0 already running in the focused
--               pane.
--
-- px0 is started bound to 127.0.0.1 on a free port, without self-update,
-- telemetry, or its own browser launch. Rex finds the port with the
-- terminal's `ports` method. For a session on another host, the URL is
-- reached through `rex forward open`, which runs on this Mac.

local TERMINAL = "com.superlogical.terminal"

-- The px0 binary: $PX0_BIN, else bin/px0 built by scripts/setup.sh, else PATH.
local function px0_bin()
  local env = os.getenv("PX0_BIN")
  if env and env ~= "" then return env end
  -- Lua reports "@/path/file.lua"; Rex reports the bare path.
  local src = debug.getinfo(1, "S").source:gsub("^@", "")
  local repo = src:match("^(/.*)/rex/[^/]+$")
  if repo then
    local f = io.open(repo .. "/bin/px0", "rb")
    if f then f:close(); return repo .. "/bin/px0" end
  end
  -- Rex's own PATH is minimal, so look where px0's installer puts it.
  local home = os.getenv("HOME") or ""
  for _, p in ipairs({ home .. "/.local/bin/px0", "/opt/homebrew/bin/px0", "/usr/local/bin/px0" }) do
    local f = io.open(p, "rb")
    if f then f:close(); return p end
  end
  return "px0"
end

local function block_call(block_id, method)
  local ok, res = pcall(rex.block.call, TERMINAL, method, { block_id = block_id })
  if ok and type(res) == "table" then return res end
  return nil
end

local function url_to_path(u)
  if type(u) ~= "string" then return nil end
  local p = u:match("^file://[^/]*(/.*)$") or u
  return (p:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

-- The directory the focused terminal is in: what the shell last reported,
-- else the foreground program's cwd, else the shell's.
local function block_dir(block_id)
  local pwd = block_call(block_id, "pwd")
  local dir = pwd and url_to_path(pwd.pwd)
  if dir and dir ~= "" then return dir end
  local proc = block_call(block_id, "process")
  if proc then
    if proc.foreground and proc.foreground.cwd then return proc.foreground.cwd end
    for _, a in ipairs(proc.ancestors or {}) do
      if a.cwd then return a.cwd end
    end
    return proc.home
  end
  return nil
end

-- The first TCP port the px0 pane listens on, waiting up to `secs`.
local function wait_port(block_id, secs)
  local tries = math.floor(secs / 0.25)
  for _ = 1, tries do
    local r = block_call(block_id, "ports")
    if r and r.ports then
      for _, p in ipairs(r.ports) do
        if p.protocol == "tcp" and p.port then return p.port end
      end
    end
    rex.exec({ "sleep", "0.25" })
  end
  return nil
end

local function open_browser(ctx, block_id, port)
  if ctx.server then
    -- Remote session: forward the pane's port to this Mac and open it.
    local h, err = rex.exec.start(
      { "rex", "-S", ctx.server, "forward", "open", block_id },
      { detach = true, stdout = false, stderr = false })
    return h ~= nil, err
  end
  local r = rex.exec({ "open", "http://127.0.0.1:" .. port .. "/" })
  return r and r.ok, r and r.stderr
end

rex.action{
  name = "px0_review",
  title = "px0: Review Here",
  description = "Start px0 on this pane's directory (or a path or PR URL) in a split, and open it.",
  category = "px0",
  keywords = "review diff pr code",
  args = { target = "string" },
  run = function(ctx, args)
    local dir = block_dir(ctx.block_id)
    local target = (args.target and args.target ~= "") and args.target or "."
    local res, err = rex.session.new_split({
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      ratio = 0.6,
      focus = false,
      layout = rex.layout.block{
        flavor = TERMINAL .. ".shell",
        label = "px0",
        options = {
          shell = "none",
          cwd = dir,
          command = { px0_bin(), "-no-open", "-no-update", "-no-telemetry",
                      "-host", "127.0.0.1", "-port", "0", target },
        },
      },
    })
    if not res then error("px0: could not open a split: " .. tostring(err)) end
    local block_id = res.block_ids[1]
    local port = wait_port(block_id, 10)
    if not port then
      error("px0: no listening port after 10s; see the px0 pane for errors")
    end
    local ok, oerr = open_browser(ctx, block_id, port)
    if not ok then error("px0: could not open the browser: " .. tostring(oerr)) end
    return { block_id = block_id, port = port, dir = dir, target = target }
  end,
}

rex.action{
  name = "px0_open",
  title = "px0: Open in Browser",
  description = "Open the px0 running in the focused pane in the browser.",
  category = "px0",
  run = function(ctx)
    local port = wait_port(ctx.block_id, 1)
    if not port then error("px0: the focused pane isn't listening on a port") end
    local ok, err = open_browser(ctx, ctx.block_id, port)
    if not ok then error("px0: could not open the browser: " .. tostring(err)) end
    return { block_id = ctx.block_id, port = port }
  end,
}
