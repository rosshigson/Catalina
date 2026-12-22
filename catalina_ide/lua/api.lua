-- api.lua - the HTTP API that the IDE's browser front end uses.
--
-- All API calls are under /api/ and use JSON. Because the server can
-- run commands, every API call must carry the session token (in the
-- X-IDE-Token header, or a "token" query parameter for EventSource),
-- and the Host and Origin headers must name this server. The token is
-- placed in the front end's index.html when it is served, so only pages
-- served by this server can learn it.

local ide = require "ide"
local util = require "util"
local http = require "http"
local jobs = require "jobs"
local build = require "build"
local project = require "project"

local json = util.json

local api = {}

local cfg = nil          -- set by api.init()
local prefs = nil

----------------------------------------------------------------------
-- preferences
----------------------------------------------------------------------

local function prefs_file()
  return util.join(cfg.data_dir, "prefs.json")
end

local function default_prefs()
  return {
    terminal = build.default_terminal(),
    build_menu = {},
    recent_projects = json.array(),
    recent_files = json.array(),
    editor = {},
  }
end

local function load_prefs()
  prefs = default_prefs()
  local text = util.read_file(prefs_file())
  if text then
    local saved = json.decode(text)
    if type(saved) == "table" then
      for k, v in pairs(saved) do prefs[k] = v end
    end
  end
end

local function save_prefs()
  util.mkdirs(cfg.data_dir)
  return util.write_file(prefs_file(), json.encode(prefs))
end

local function remember(list_name, path, max)
  local list = prefs[list_name]
  for i = #list, 1, -1 do
    if list[i] == path then table.remove(list, i) end
  end
  table.insert(list, 1, path)
  while #list > (max or 10) do table.remove(list) end
  save_prefs()
end

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------

local function body_json(req)
  if not req.body or req.body == "" then return {} end
  local v, err = json.decode(req.body)
  if type(v) ~= "table" then return nil, err or "expected a JSON object" end
  return v
end

local function abs(path)
  if not path or path == "" then return nil end
  return util.absolute(path, cfg.start_dir)
end

local function load_project(path)
  if not path or path == "" then return nil end
  return project.load(abs(path))
end

local function current_menu(proj)
  return build.merge(build.defaults(), prefs.build_menu, proj and proj.build_menu)
end

----------------------------------------------------------------------
-- routes
----------------------------------------------------------------------

local routes = {}

local function route(method, pattern, fn)
  routes[#routes + 1] = { method = method, pattern = "^" .. pattern .. "$", fn = fn }
end

route("GET", "/api/info", function(req)
  return http.json_response({
    version = ide.version,
    platform = ide.platform(),
    lccdir = os.getenv("LCCDIR") or json.null,
    start_dir = cfg.start_dir,
    home = os.getenv("HOME") or os.getenv("USERPROFILE") or cfg.start_dir,
    open = cfg.open or json.null,
    sep = util.windows and "\\" or "/",
  })
end)

route("GET", "/api/prefs", function(req)
  return http.json_response(prefs)
end)

route("PUT", "/api/prefs", function(req)
  local v, err = body_json(req)
  if not v then return http.error_response(400, err) end
  for k, val in pairs(v) do prefs[k] = val end
  local ok, werr = save_prefs()
  if not ok then return http.error_response(500, werr) end
  return http.json_response(prefs)
end)

-- places for the file dialog: drives on Windows; the root folder and
-- mounted media on Linux; plus the home and Catalina folders
route("GET", "/api/places", function(req)
  local places, seen = {}, {}
  local function add(path, name, kind)
    if path and path ~= "" and not seen[path] and ide.stat(path) then
      seen[path] = true
      places[#places + 1] = { path = util.normpath(path), name = name, kind = kind }
    end
  end
  add(os.getenv("USERPROFILE") or os.getenv("HOME"), "Home", "home")
  add(os.getenv("LCCDIR"), "Catalina", "catalina")
  if util.windows then
    for _, d in ipairs(ide.drives()) do
      local name = d.path:sub(1, 2)
      if d.label then name = d.label .. " (" .. name .. ")" end
      places[#places + 1] = { path = d.path, name = name, kind = d.type }
    end
  else
    add("/", "File System", "fixed")
    local user = os.getenv("USER") or ""
    for _, base in ipairs({ "/media/" .. user, "/run/media/" .. user, "/media", "/mnt" }) do
      local entries = ide.listdir(base)
      for _, e in ipairs(entries or {}) do
        local full = base .. "/" .. e.name
        if e.dir and e.name:sub(1, 1) ~= "." and full ~= "/media/" .. user then
          add(full, e.name, "removable")
        end
      end
    end
  end
  return http.json_response({ places = json.array(places) })
end)

-- list a directory
route("GET", "/api/dir", function(req)
  local path = abs(req.query.path) or cfg.start_dir
  local entries, err = ide.listdir(path)
  if not entries then return http.error_response(404, err) end
  table.sort(entries, function(a, b)
    if a.dir ~= b.dir then return a.dir end
    return a.name:lower() < b.name:lower()
  end)
  return http.json_response({
    path = util.normpath(path),
    parent = util.dirname(path),
    entries = json.array(entries),
  })
end)

-- read a file
route("GET", "/api/file", function(req)
  local path = abs(req.query.path)
  if not path then return http.error_response(400, "no path") end
  local st = ide.stat(path)
  if not st then return http.error_response(404, "file not found") end
  if st.dir then return http.error_response(400, "that is a directory") end
  local data, err = util.read_file(path)
  if not data then return http.error_response(403, err) end
  if req.query.recent ~= "0" then remember("recent_files", path, 20) end
  return http.json_response({
    path = util.normpath(path),
    content = data,
    mtime = st.mtime,
    size = st.size,
    utf8 = utf8.len(data) ~= nil,
  })
end)

-- save a file. If "mtime" is given and the file has changed on disk
-- since then, the save is refused unless "force" is true.
route("PUT", "/api/file", function(req)
  local v, err = body_json(req)
  if not v then return http.error_response(400, err) end
  local path = abs(v.path)
  if not path or type(v.content) ~= "string" then
    return http.error_response(400, "need path and content")
  end
  local st = ide.stat(path)
  if st and v.mtime and not v.force and st.mtime > v.mtime then
    return http.json_response({ error = "changed on disk", mtime = st.mtime }, 409)
  end
  local ok, werr = util.write_file(path, v.content)
  if not ok then return http.error_response(403, werr) end
  st = ide.stat(path)
  return http.json_response({ path = util.normpath(path), mtime = st and st.mtime or 0 })
end)

route("POST", "/api/mkdir", function(req)
  local v, err = body_json(req)
  if not v then return http.error_response(400, err) end
  local path = abs(v.path)
  if not path then return http.error_response(400, "no path") end
  local ok, merr = util.mkdirs(path)
  if not ok then return http.error_response(403, merr) end
  return http.json_response({ path = util.normpath(path) })
end)

-- open a project
route("GET", "/api/project", function(req)
  local proj, err = load_project(req.query.path)
  if not proj then return http.error_response(404, err or "no project") end
  remember("recent_projects", proj.file)
  return http.json_response(project.describe(proj))
end)

-- create a new project (fails if the file exists)
route("POST", "/api/project", function(req)
  local v, err = body_json(req)
  if not v then return http.error_response(400, err) end
  local path = abs(v.path)
  if not path then return http.error_response(400, "no path") end
  if not path:match("%.geany$") then path = path .. ".geany" end
  if util.exists(path) then return http.error_response(409, "project file exists") end
  local proj = project.new(path, v.name)
  for _, f in ipairs({ "description", "options", "baudrate", "loader" }) do
    if type(v[f]) == "string" then proj[f] = v[f] end
  end
  util.mkdirs(util.dirname(path))
  local ok, werr = project.save(proj)
  if not ok then return http.error_response(403, werr) end
  remember("recent_projects", proj.file)
  return http.json_response(project.describe(project.load(path)))
end)

-- save project settings
route("PUT", "/api/project", function(req)
  local v, err = body_json(req)
  if not v then return http.error_response(400, err) end
  local proj, lerr = load_project(v.file)
  if not proj then return http.error_response(404, lerr or "no project") end
  for _, f in ipairs({ "name", "description", "options", "baudrate", "loader",
                       "file_patterns", "base_path" }) do
    if type(v[f]) == "string" then proj[f] = v[f] end
  end
  if type(v.build_menu) == "table" then
    proj.build_menu = {}
    for k, val in pairs(v.build_menu) do
      if type(val) == "string" then proj.build_menu[k] = val end
    end
  end
  if type(v.members) == "table" then
    proj.members = {}
    for _, m in ipairs(v.members) do
      if type(m) == "string" then proj.members[#proj.members + 1] = abs(m) end
    end
  else
    proj.members = nil
  end
  if type(v.files) == "table" then
    proj.files = {}
    for _, f in ipairs(v.files) do
      if type(f) == "table" and type(f.path) == "string" then
        proj.files[#proj.files + 1] = { path = abs(f.path), pos = tonumber(f.pos) or 0 }
      end
    end
    proj.current_page = tonumber(v.current_page) or 0
  else
    proj.files = nil
  end
  local ok, werr = project.save(proj)
  if not ok then return http.error_response(403, werr) end
  return http.json_response(project.describe(project.load(proj.file)))
end)

-- the build menu, for a project (or none)
route("GET", "/api/build/menu", function(req)
  local proj = load_project(req.query.project)
  local menu = current_menu(proj)
  return http.json_response({
    items = build.describe(menu),
    defaults = build.describe(build.merge(build.defaults(), prefs.build_menu)),
  })
end)

-- run a build menu item: { id = "FT_00", project=, file=, line=, extra= }
route("POST", "/api/build/run", function(req)
  local v, err = body_json(req)
  if not v then return http.error_response(400, err) end
  if type(v.id) ~= "string" or not v.id:match("^%u%u_%d%d$") then
    return http.error_response(400, "bad command id")
  end
  local proj = nil
  if v.project and v.project ~= "" then
    local perr
    proj, perr = load_project(v.project)
    if not proj then return http.error_response(404, perr) end
  end
  local spec, serr = build.prepare(v.id, {
    menu = current_menu(proj),
    file = abs(v.file),
    line = tonumber(v.line),
    project = proj,
    extra = type(v.extra) == "string" and v.extra or nil,
    terminal_template = prefs.terminal,
    tmpdir = util.join(cfg.data_dir, "tmp"),
  })
  if not spec then return http.error_response(400, serr) end
  local job, jerr = jobs.start(spec)
  if not job then return http.error_response(500, jerr) end
  return http.json_response(jobs.info(job))
end)

-- run any command: { command=, dir=, terminal=bool, project=, file= }
-- placeholders are substituted as for build commands
route("POST", "/api/run", function(req)
  local v, err = body_json(req)
  if not v then return http.error_response(400, err) end
  if type(v.command) ~= "string" or v.command == "" then
    return http.error_response(400, "no command")
  end
  local proj = load_project(v.project)
  local menu = { XX_00_LB = v.label or "Run", XX_00_CM = v.command,
                 XX_00_WD = v.dir or "", XX_00_TM = v.terminal and "true" or nil }
  local spec, serr = build.prepare("XX_00", {
    menu = menu, file = abs(v.file), line = tonumber(v.line), project = proj,
    terminal_template = prefs.terminal, tmpdir = util.join(cfg.data_dir, "tmp"),
  })
  if not spec then return http.error_response(400, serr) end
  local job, jerr = jobs.start(spec)
  if not job then return http.error_response(500, jerr) end
  return http.json_response(jobs.info(job))
end)

route("GET", "/api/jobs", function(req)
  return http.json_response(jobs.all())
end)

route("GET", "/api/jobs/(%d+)", function(req, id)
  local job = jobs.get(id)
  if not job then return http.error_response(404) end
  local info = jobs.info(job)
  info.output = table.concat(job.output)
  return http.json_response(info)
end)

route("GET", "/api/jobs/(%d+)/events", function(req, id)
  local job = jobs.get(id)
  if not job then return http.error_response(404) end
  return jobs.watch(job)
end)

route("POST", "/api/jobs/(%d+)/kill", function(req, id)
  if not jobs.kill(id) then return http.error_response(404) end
  return http.json_response({ ok = true })
end)

route("POST", "/api/shutdown", function(req)
  cfg.quit = true
  return http.json_response({ ok = true })
end)

----------------------------------------------------------------------
-- static files (the front end)
----------------------------------------------------------------------

local function static(req)
  local rel = req.path
  if rel == "/" then rel = "/index.html" end
  -- refuse anything that could leave the www folder
  if rel:find("..", 1, true) or rel:find("\\", 1, true) or rel:find(":", 1, true)
     or rel:find("%z") then
    return http.error_response(404)
  end
  local path = cfg.www_dir .. rel
  local st = ide.stat(path)
  if not st or st.dir then return http.error_response(404) end
  local data = util.read_file(path)
  if not data then return http.error_response(404) end
  local ext = util.extension(path):lower()
  if rel == "/index.html" then
    data = data:gsub("{{IDE_TOKEN}}", cfg.token)
  end
  return {
    status = 200,
    headers = { ["Content-Type"] = http.mime[ext] or "application/octet-stream" },
    body = data,
  }
end

----------------------------------------------------------------------
-- request handler
----------------------------------------------------------------------

local function host_ok(req)
  local host = req.headers["host"]
  if not host then return false end
  for _, h in ipairs(cfg.allowed_hosts) do
    if host == h then return true end
  end
  return false
end

local function origin_ok(req)
  local origin = req.headers["origin"]
  if origin == nil then return true end
  for _, h in ipairs(cfg.allowed_hosts) do
    if origin == "http://" .. h then return true end
  end
  return false
end

-- documents for the Help menu: /docs/<name>.pdf is looked for in the
-- IDE's own folder, then in Catalina's documents folder
local function document(req)
  local name = req.path:sub(7)
  if name == "" or name:find("[/\\:%z]") or name:find("..", 1, true)
     or not name:lower():match("%.pdf$") then
    return http.error_response(404)
  end
  local dirs = { util.dirname(cfg.www_dir) }
  local lccdir = os.getenv("LCCDIR")
  if lccdir and lccdir ~= "" then dirs[#dirs + 1] = util.join(lccdir, "documents") end
  for _, dir in ipairs(dirs) do
    local path = util.join(dir, name)
    local st = ide.stat(path)
    if st and not st.dir then
      local data = util.read_file(path)
      if data then
        return {
          status = 200,
          headers = { ["Content-Type"] = "application/pdf" },
          body = data,
        }
      end
    end
  end
  return http.error_response(404, "document not found: " .. name)
end

function api.handle(req)
  if not host_ok(req) then
    return http.error_response(403, "bad host")
  end
  if req.path:sub(1, 5) ~= "/api/" then
    if req.method ~= "GET" and req.method ~= "HEAD" then
      return http.error_response(405)
    end
    if req.path:sub(1, 6) == "/docs/" then return document(req) end
    return static(req)
  end
  if not origin_ok(req) then
    return http.error_response(403, "bad origin")
  end
  local token = req.headers["x-ide-token"] or req.query.token
  if token ~= cfg.token then
    return http.error_response(403, "bad token")
  end
  local method_seen = false
  for _, r in ipairs(routes) do
    local caps = { req.path:match(r.pattern) }
    if #caps > 0 then
      if r.method == req.method then
        if caps[1] == req.path and #caps == 1 then caps = {} end
        return r.fn(req, table.unpack(caps))
      end
      method_seen = true
    end
  end
  if method_seen then return http.error_response(405) end
  return http.error_response(404)
end

-- remove terminal scripts left behind by an earlier run
local function clean_tmp()
  local dir = util.join(cfg.data_dir, "tmp")
  local entries = ide.listdir(dir)
  if not entries then return end
  for _, e in ipairs(entries) do
    if not e.dir and e.name:match("^run_%x+%.%a+$") then
      os.remove(util.join(dir, e.name))
    end
  end
end

function api.init(config)
  cfg = config
  load_prefs()
  clean_tmp()
end

function api.prefs()
  return prefs
end

return api
