-- project.lua - Geany project (.geany) files for the Catalina IDE.
--
-- The IDE reads and writes the same project files as Catalina's Geany,
-- so a project can be used with either. Only the groups and keys the
-- IDE understands are changed when saving; everything else in the file
-- is kept as it was.

local util = require "util"

local project = {}

local FIELDS = { "name", "description", "options", "baudrate", "loader",
                 "file_patterns" }

-- decode one FILE_NAME_n entry of the [files] group. Geany writes
-- pos;filetype;readonly;encoding;use_tabs;auto_indent;line_wrap;path;...
local function decode_file_entry(v)
  local parts = {}
  for p in (v .. ";"):gmatch("([^;]*);") do parts[#parts + 1] = p end
  local path = parts[8]
  if not path or path == "" then return nil end
  path = util.url_decode((path:gsub("+", "%%2B")))
  return { path = path, pos = tonumber(parts[1]) or 0 }
end

-- Geany stores paths relative to the project base when it can, and
-- escapes them like URIs (including "/")
local function encode_file_entry(f, base_dir)
  local path = util.normpath(f.path)
  local prefix = base_dir:sub(-1) == "/" and base_dir or (base_dir .. "/")
  if path:sub(1, #prefix) == prefix then
    path = path:sub(#prefix + 1)
  end
  path = path:gsub("[^%w%-%._~]", function(c)
    return string.format("%%%02X", c:byte())
  end)
  -- keep Geany's layout, with sensible defaults for the other fields
  return table.concat({
    tostring(f.pos or 0), "C", "0", "EUTF-8", "1", "1", "0",
    path, "0", "4",
  }, ";")
end

-- load a project file. Returns a table:
--   file, base_dir (absolute), name, description, options, baudrate,
--   loader, file_patterns, build_menu = { key = value }, files = {...}
function project.load(path)
  path = util.absolute(path)
  local text, err = util.read_file(path)
  if not text then return nil, err end
  local ini = util.ini_parse(text)
  local p = { file = path, build_menu = {}, files = util.json.array() }
  for _, f in ipairs(FIELDS) do
    p[f] = util.ini_unescape(util.ini_get(ini, "project", f)) or ""
  end
  if p.name == "" then p.name = util.stem(path) end
  local base = util.ini_unescape(util.ini_get(ini, "project", "base_path")) or "./"
  p.base_path = base
  p.base_dir = util.absolute(base, util.dirname(path))
  local bm = ini.groups["build-menu"]
  if bm then
    for k, v in pairs(bm.values) do p.build_menu[k] = util.ini_unescape(v) end
  end
  -- files that belong to the project (the IDE's own group; Geany
  -- ignores it). Paths are relative to the project base.
  p.members = util.json.array()
  local members = ini.groups["project-files"]
  if members then
    local list = {}
    for k, v in pairs(members.values) do
      local n = k:match("^FILE_(%d+)$")
      if n and v ~= "" then
        list[#list + 1] = { n = tonumber(n), path = util.absolute(util.ini_unescape(v), p.base_dir) }
      end
    end
    table.sort(list, function(a, b) return a.n < b.n end)
    for _, e in ipairs(list) do p.members[#p.members + 1] = e.path end
  end
  local files = ini.groups["files"]
  if files then
    local entries = {}
    for k, v in pairs(files.values) do
      local n = k:match("^FILE_NAME_(%d+)$")
      if n then
        local e = decode_file_entry(v)
        if e then
          e.path = util.absolute(e.path, p.base_dir)
          entries[#entries + 1] = { n = tonumber(n), entry = e }
        end
      end
    end
    table.sort(entries, function(a, b) return a.n < b.n end)
    for _, e in ipairs(entries) do p.files[#p.files + 1] = e.entry end
    p.current_page = tonumber(util.ini_get(ini, "files", "current_page")) or 0
  end
  return p
end

-- save the fields in p back to its project file (creating it if needed)
function project.save(p)
  local text = util.read_file(p.file)
  local ini
  if text then
    ini = util.ini_parse(text)
  else
    ini = util.ini_parse("")
  end
  for _, f in ipairs(FIELDS) do
    if p[f] ~= nil then
      util.ini_set(ini, "project", f, util.ini_escape(p[f]))
    end
  end
  util.ini_set(ini, "project", "base_path", util.ini_escape(p.base_path or "./"))
  if p.build_menu then
    -- replace the whole [build-menu] group with the given keys
    local g = ini.groups["build-menu"]
    if g then
      for _, k in ipairs(g.order) do
        if type(k) == "string" then g.values[k] = nil end
      end
      g.order = {}
    end
    local keys = {}
    for k in pairs(p.build_menu) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
      util.ini_set(ini, "build-menu", k, util.ini_escape(p.build_menu[k]))
    end
  end
  if p.members then
    local g = ini.groups["project-files"]
    if g then
      local old = {}
      for _, k in ipairs(g.order) do
        if type(k) == "string" then old[#old + 1] = k end
      end
      for _, k in ipairs(old) do util.ini_set(ini, "project-files", k, nil) end
    end
    local prefix = p.base_dir:sub(-1) == "/" and p.base_dir or (p.base_dir .. "/")
    for i, path in ipairs(p.members) do
      path = util.normpath(path)
      if path:sub(1, #prefix) == prefix then path = path:sub(#prefix + 1) end
      util.ini_set(ini, "project-files", "FILE_" .. (i - 1), util.ini_escape(path))
    end
  end
  if p.files then
    local g = ini.groups["files"]
    if g then
      local old = {}
      for _, k in ipairs(g.order) do
        if type(k) == "string" and k:match("^FILE_NAME_") then old[#old + 1] = k end
      end
      for _, k in ipairs(old) do util.ini_set(ini, "files", k, nil) end
    end
    for i, f in ipairs(p.files) do
      util.ini_set(ini, "files", "FILE_NAME_" .. (i - 1), encode_file_entry(f, p.base_dir))
    end
    util.ini_set(ini, "files", "current_page", tostring(p.current_page or 0))
  end
  return util.write_file(p.file, util.ini_write(ini))
end

-- a new project, in the style of Catalina's Geany projects
function project.new(path, name)
  path = util.absolute(path)
  local p = {
    file = path,
    name = name or util.stem(path),
    description = "",
    options = "",
    baudrate = "",
    loader = "",
    file_patterns = "",
    base_path = "./",
    base_dir = util.dirname(path),
    build_menu = {},
    files = util.json.array(),
    members = util.json.array(),
  }
  return p
end

-- the parts of a project that the browser sees
function project.describe(p)
  return {
    file = p.file,
    name = p.name,
    description = p.description,
    options = p.options,
    baudrate = p.baudrate,
    loader = p.loader,
    file_patterns = p.file_patterns,
    base_path = p.base_path,
    base_dir = p.base_dir,
    build_menu = p.build_menu,
    files = p.files,
    members = p.members or util.json.array(),
    current_page = p.current_page or 0,
  }
end

return project
