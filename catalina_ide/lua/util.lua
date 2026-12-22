-- util.lua - helpers for the Catalina IDE: paths, JSON, INI files, URLs.

local ide = require "ide"

local util = {}

util.windows = (ide.platform() == "windows")

----------------------------------------------------------------------
-- paths
----------------------------------------------------------------------

-- normalise a path to use forward slashes (Windows accepts both)
function util.normpath(p)
  if p == nil then return nil end
  p = p:gsub("\\", "/")
  if #p > 1 then
    p = p:gsub("/+$", "")
    if p:match("^%a:$") then p = p .. "/" end
  end
  return p
end

-- convert a path to the native form, for use in commands
function util.native(p)
  if p == nil then return nil end
  if util.windows then
    return (p:gsub("/", "\\"))
  end
  return p
end

function util.join(a, b)
  if b:match("^/") or b:match("^%a:[/\\]") then return b end
  if a:sub(-1) == "/" then return a .. b end
  return a .. "/" .. b
end

function util.dirname(p)
  p = util.normpath(p)
  local d = p:match("^(.*)/[^/]*$")
  if d == nil then return "." end
  if d == "" then return "/" end
  if d:match("^%a:$") then return d .. "/" end
  return d
end

function util.basename(p)
  p = util.normpath(p)
  return p:match("([^/]*)$")
end

-- filename without its extension
function util.stem(p)
  local b = util.basename(p)
  return b:match("^(.+)%.[^.]*$") or b
end

function util.extension(p)
  return util.basename(p):match("%.([^.]+)$") or ""
end

function util.is_absolute(p)
  return p:match("^/") ~= nil or p:match("^%a:[/\\]") ~= nil
end

-- make a path absolute (relative to base, or the current directory)
function util.absolute(p, base)
  p = util.normpath(p)
  if not util.is_absolute(p) then
    p = util.join(base or util.normpath(ide.getcwd()), p)
  end
  -- remove "." and ".." components
  local prefix, rest = p:match("^(%a:/)(.*)$")
  if not prefix then prefix, rest = p:match("^(/)(.*)$") end
  local parts = {}
  for part in rest:gmatch("[^/]+") do
    if part == ".." then
      if #parts > 0 then table.remove(parts) end
    elseif part ~= "." then
      parts[#parts + 1] = part
    end
  end
  return prefix .. table.concat(parts, "/")
end

function util.exists(p)
  return ide.stat(p) ~= nil
end

function util.is_dir(p)
  local st = ide.stat(p)
  return st ~= nil and st.dir
end

-- create a directory and its parents
function util.mkdirs(p)
  p = util.normpath(p)
  if util.is_dir(p) then return true end
  local parent = util.dirname(p)
  if parent ~= p then util.mkdirs(parent) end
  return ide.mkdir(p)
end

function util.read_file(p)
  local f, err = io.open(p, "rb")
  if not f then return nil, err end
  local data = f:read("a")
  f:close()
  return data
end

function util.write_file(p, data)
  local f, err = io.open(p, "wb")
  if not f then return nil, err end
  local ok, werr = f:write(data)
  f:close()
  if not ok then return nil, werr end
  return true
end

----------------------------------------------------------------------
-- JSON
----------------------------------------------------------------------

local json = {}
util.json = json

-- a value that encodes as JSON null
json.null = setmetatable({}, { __tojson = function() return "null" end })

-- mark a table so that it encodes as an array even when empty
function json.array(t)
  return setmetatable(t or {}, { __jsonarray = true })
end

local escapes = {
  ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f",
  ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t",
}

local function encode_string(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    return escapes[c] or string.format("\\u%04x", c:byte())
  end) .. '"'
end

local function is_array(t)
  local mt = getmetatable(t)
  if mt and mt.__jsonarray then return true end
  local n = 0
  for k in pairs(t) do
    if math.type(k) ~= "integer" or k < 1 then return false end
    n = n + 1
  end
  return n > 0 and n == #t
end

local function encode(v, out)
  local t = type(v)
  if v == nil or v == json.null then
    out[#out + 1] = "null"
  elseif t == "boolean" then
    out[#out + 1] = tostring(v)
  elseif t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then
      out[#out + 1] = "null"
    elseif math.type(v) == "integer" then
      out[#out + 1] = tostring(v)
    else
      out[#out + 1] = string.format("%.14g", v)
    end
  elseif t == "string" then
    out[#out + 1] = encode_string(v)
  elseif t == "table" then
    if is_array(v) then
      out[#out + 1] = "["
      for i = 1, #v do
        if i > 1 then out[#out + 1] = "," end
        encode(v[i], out)
      end
      out[#out + 1] = "]"
    else
      local keys = {}
      for k in pairs(v) do keys[#keys + 1] = tostring(k) end
      table.sort(keys)
      out[#out + 1] = "{"
      for i, k in ipairs(keys) do
        if i > 1 then out[#out + 1] = "," end
        out[#out + 1] = encode_string(k)
        out[#out + 1] = ":"
        local val = v[k]
        if val == nil then val = v[tonumber(k)] end
        encode(val, out)
      end
      out[#out + 1] = "}"
    end
  else
    error("cannot encode " .. t .. " as JSON")
  end
end

function json.encode(v)
  local out = {}
  encode(v, out)
  return table.concat(out)
end

local function decode_error(s, pos, msg)
  error(string.format("JSON error at position %d: %s", pos, msg), 0)
end

local function skip_ws(s, pos)
  return s:find("[^ \t\r\n]", pos) or (#s + 1)
end

local decode_value

local function utf8_char(code)
  return utf8.char(code)
end

local function decode_string(s, pos)
  -- pos is at the opening quote
  local out = {}
  local i = pos + 1
  while true do
    local j = s:find('["\\]', i)
    if not j then decode_error(s, pos, "unterminated string") end
    out[#out + 1] = s:sub(i, j - 1)
    if s:sub(j, j) == '"' then
      return table.concat(out), j + 1
    end
    local c = s:sub(j + 1, j + 1)
    if c == "u" then
      local hex = s:sub(j + 2, j + 5)
      local code = tonumber(hex, 16)
      if not code then decode_error(s, j, "bad unicode escape") end
      local next_i = j + 6
      if code >= 0xD800 and code <= 0xDBFF and s:sub(next_i, next_i + 1) == "\\u" then
        local low = tonumber(s:sub(next_i + 2, next_i + 5), 16)
        if low and low >= 0xDC00 and low <= 0xDFFF then
          code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
          next_i = next_i + 6
        end
      end
      out[#out + 1] = utf8_char(code)
      i = next_i
    else
      local map = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t",
                    ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
      if not map[c] then decode_error(s, j, "bad escape") end
      out[#out + 1] = map[c]
      i = j + 2
    end
  end
end

decode_value = function(s, pos)
  pos = skip_ws(s, pos)
  local c = s:sub(pos, pos)
  if c == "{" then
    local obj = {}
    pos = skip_ws(s, pos + 1)
    if s:sub(pos, pos) == "}" then return obj, pos + 1 end
    while true do
      pos = skip_ws(s, pos)
      if s:sub(pos, pos) ~= '"' then decode_error(s, pos, "expected key") end
      local key
      key, pos = decode_string(s, pos)
      pos = skip_ws(s, pos)
      if s:sub(pos, pos) ~= ":" then decode_error(s, pos, "expected ':'") end
      local val
      val, pos = decode_value(s, pos + 1)
      obj[key] = val
      pos = skip_ws(s, pos)
      local d = s:sub(pos, pos)
      if d == "}" then return obj, pos + 1 end
      if d ~= "," then decode_error(s, pos, "expected ',' or '}'") end
      pos = pos + 1
    end
  elseif c == "[" then
    local arr = json.array()
    pos = skip_ws(s, pos + 1)
    if s:sub(pos, pos) == "]" then return arr, pos + 1 end
    while true do
      local val
      val, pos = decode_value(s, pos)
      arr[#arr + 1] = val
      pos = skip_ws(s, pos)
      local d = s:sub(pos, pos)
      if d == "]" then return arr, pos + 1 end
      if d ~= "," then decode_error(s, pos, "expected ',' or ']'") end
      pos = pos + 1
    end
  elseif c == '"' then
    return decode_string(s, pos)
  elseif s:sub(pos, pos + 3) == "true" then
    return true, pos + 4
  elseif s:sub(pos, pos + 4) == "false" then
    return false, pos + 5
  elseif s:sub(pos, pos + 3) == "null" then
    return nil, pos + 4
  else
    local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
    if not num or num == "" then decode_error(s, pos, "unexpected character") end
    return math.tointeger(tonumber(num)) or tonumber(num), pos + #num
  end
end

function json.decode(s)
  local ok, v, pos = pcall(decode_value, s, 1)
  if not ok then return nil, v end
  pos = skip_ws(s, pos)
  if pos <= #s then return nil, "trailing characters in JSON" end
  return v
end

----------------------------------------------------------------------
-- INI (GLib key file) files, as used for Geany projects
----------------------------------------------------------------------

-- Parse into { order = {group,...}, groups = { name = { order = {key,...},
-- values = { key = value } } } }, keeping comments and order so that a
-- file can be written back with only the changed values altered.
function util.ini_parse(text)
  local ini = { order = {}, groups = {}, preamble = {} }
  local current = nil
  for line in (text .. "\n"):gmatch("(.-)\r?\n") do
    local group = line:match("^%s*%[(.-)%]%s*$")
    if group then
      current = ini.groups[group]
      if not current then
        current = { order = {}, values = {}, comments = {} }
        ini.groups[group] = current
        ini.order[#ini.order + 1] = group
      end
    elseif line:match("^%s*#") or line:match("^%s*$") then
      if current then
        current.order[#current.order + 1] = { comment = line }
      else
        ini.preamble[#ini.preamble + 1] = line
      end
    else
      local key, value = line:match("^([^=]-)%s*=%s?(.*)$")
      if key and current then
        key = key:match("^%s*(.-)%s*$")
        if current.values[key] == nil then
          current.order[#current.order + 1] = key
        end
        current.values[key] = value
      end
    end
  end
  -- drop trailing blank lines from each group, they are re-added on write
  for _, g in pairs(ini.groups) do
    while #g.order > 0 and type(g.order[#g.order]) == "table"
          and g.order[#g.order].comment:match("^%s*$") do
      table.remove(g.order)
    end
  end
  return ini
end

-- GLib key file string escapes
function util.ini_unescape(v)
  if v == nil then return nil end
  return (v:gsub("\\(.)", { n = "\n", t = "\t", r = "\r", s = " ", ["\\"] = "\\" }))
end

function util.ini_escape(v)
  v = tostring(v)
  v = v:gsub("\\", "\\\\"):gsub("\n", "\\n"):gsub("\t", "\\t"):gsub("\r", "\\r")
  if v:sub(1, 1) == " " then v = "\\s" .. v:sub(2) end
  return v
end

function util.ini_get(ini, group, key)
  local g = ini.groups[group]
  if not g then return nil end
  return g.values[key]
end

function util.ini_set(ini, group, key, value)
  local g = ini.groups[group]
  if not g then
    g = { order = {}, values = {}, comments = {} }
    ini.groups[group] = g
    ini.order[#ini.order + 1] = group
  end
  if value == nil then
    if g.values[key] ~= nil then
      g.values[key] = nil
      for i, k in ipairs(g.order) do
        if k == key then table.remove(g.order, i) break end
      end
    end
    return
  end
  if g.values[key] == nil then
    g.order[#g.order + 1] = key
  end
  g.values[key] = value
end

function util.ini_write(ini)
  local out = {}
  for _, line in ipairs(ini.preamble) do out[#out + 1] = line end
  for gi, name in ipairs(ini.order) do
    local g = ini.groups[name]
    if gi > 1 or #out > 0 then
      if #out > 0 and out[#out] ~= "" then out[#out + 1] = "" end
    end
    out[#out + 1] = "[" .. name .. "]"
    for _, k in ipairs(g.order) do
      if type(k) == "table" then
        out[#out + 1] = k.comment
      elseif g.values[k] ~= nil then
        out[#out + 1] = k .. "=" .. g.values[k]
      end
    end
  end
  return table.concat(out, "\n") .. "\n"
end

----------------------------------------------------------------------
-- URLs
----------------------------------------------------------------------

function util.url_decode(s)
  s = s:gsub("+", " ")
  return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

function util.url_encode(s)
  return (s:gsub("[^%w%-%._~/]", function(c)
    return string.format("%%%02X", c:byte())
  end))
end

function util.parse_query(q)
  local t = {}
  if q == nil or q == "" then return t end
  for pair in q:gmatch("[^&]+") do
    local k, v = pair:match("^([^=]*)=?(.*)$")
    t[util.url_decode(k)] = util.url_decode(v)
  end
  return t
end

----------------------------------------------------------------------
-- misc
----------------------------------------------------------------------

function util.log(fmt, ...)
  io.stderr:write(os.date("%H:%M:%S "), string.format(fmt, ...), "\n")
  io.stderr:flush()
end

function util.copy(t)
  if type(t) ~= "table" then return t end
  local c = {}
  for k, v in pairs(t) do c[k] = util.copy(v) end
  return setmetatable(c, getmetatable(t))
end

return util
