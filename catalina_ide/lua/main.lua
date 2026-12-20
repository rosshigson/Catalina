-- main.lua - entry point of the Catalina browser-based IDE.
--
-- usage: catalina_ide [options] [project.geany | file | directory]
--
--    -p port      port to listen on (default 8077, or the next free one)
--    -n           do not open a browser
--    -h           show this help
--
-- The server only accepts connections from this computer.

local ide = require "ide"
local util = require "util"
local http = require "http"
local jobs = require "jobs"
local api = require "api"

local DEFAULT_PORT = 8077
local PORT_TRIES = 20

local function usage()
  print("Catalina IDE version " .. ide.version)
  print("usage: catalina_ide [options] [project.geany | file | directory]")
  print("   -p port   port to listen on (default " .. DEFAULT_PORT .. ")")
  print("   -n        do not open a browser")
  print("   -L dir    folder holding the IDE's Lua scripts")
  print("   -h        show this help")
end

local function data_dir()
  if util.windows then
    local appdata = os.getenv("APPDATA") or os.getenv("USERPROFILE") or "."
    return util.join(util.normpath(appdata), "catalina_ide")
  end
  local xdg = os.getenv("XDG_CONFIG_HOME")
  if xdg and xdg ~= "" then return util.join(xdg, "catalina_ide") end
  return util.join(os.getenv("HOME") or ".", ".config/catalina_ide")
end

local function open_browser(url)
  local cmd
  if util.windows then
    cmd = string.format('start "" "%s"', url)
  else
    cmd = string.format("xdg-open '%s' >/dev/null 2>&1", url)
  end
  local proc = ide.spawn(cmd)
  return proc ~= nil
end

local function main()
  local port = nil
  local browser = true
  local open = nil
  local i = 1
  while i <= #arg do
    local a = arg[i]
    if a == "-p" then
      i = i + 1
      port = tonumber(arg[i])
      if not port then usage() return 1 end
    elseif a:match("^-p%d+$") then
      port = tonumber(a:sub(3))
    elseif a == "-n" then
      browser = false
    elseif a == "-h" or a == "--help" or a == "/?" then
      usage()
      return 0
    elseif a:sub(1, 1) == "-" then
      io.stderr:write("unknown option " .. a .. "\n")
      usage()
      return 1
    else
      open = a
    end
    i = i + 1
  end

  local start_dir = util.normpath(ide.getcwd())
  -- as in catalina_geany, "name" opens "name.geany" if that exists
  if open then
    if not util.exists(open) and util.exists(open .. ".geany") then
      open = open .. ".geany"
    end
    open = util.absolute(open, start_dir)
    if not util.exists(open) then
      io.stderr:write("cannot find " .. open .. "\n")
      return 1
    end
  end

  local script_dir = util.absolute(IDE_SCRIPT_DIR, start_dir)
  local cfg = {
    start_dir = start_dir,
    www_dir = util.join(util.dirname(script_dir), "www"),
    data_dir = data_dir(),
    token = ide.random_hex(16),
    open = open,
    quit = false,
  }
  api.init(cfg)

  local first = port or DEFAULT_PORT
  local tries = port and 1 or PORT_TRIES
  local ok, err
  for p = first, first + tries - 1 do
    ok, err = http.listen("127.0.0.1", p, api.handle)
    if ok then port = p break end
  end
  if not ok then
    io.stderr:write(string.format("cannot listen on port %d: %s\n", first, err))
    return 1
  end
  cfg.allowed_hosts = {
    "127.0.0.1:" .. port,
    "localhost:" .. port,
  }

  local url = string.format("http://127.0.0.1:%d/", port)
  print("Catalina IDE " .. ide.version .. " running at " .. url)
  print("Press Ctrl+C here to stop it.")
  io.stdout:flush()
  if browser then open_browser(url) end

  while not cfg.quit do
    http.poll(20)
    jobs.poll()
  end
  -- let the last response go out
  for _ = 1, 10 do http.poll(10) end
  jobs.kill_all()
  http.close()
  print("Catalina IDE stopped.")
  return 0
end

local code = main()
os.exit(code or 0)
