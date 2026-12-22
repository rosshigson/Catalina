-- http.lua - a small HTTP/1.1 server for the Catalina IDE.
--
-- It runs on one thread, using ide.select() to wait for sockets. Each
-- request is passed to a handler function, which returns a response
-- table { status=, headers=, body= } or a stream table
-- { status=, headers=, stream=true }. A stream stays open, and the
-- application writes to it with http.stream_write() (used for
-- Server-Sent Events). Connections are closed after each normal
-- response, which keeps the server simple.

local ide = require "ide"
local util = require "util"

local http = {}

local MAX_HEADER = 64 * 1024
local MAX_BODY = 32 * 1024 * 1024
local IDLE_TIMEOUT = 30000

local status_text = {
  [200] = "OK", [204] = "No Content", [304] = "Not Modified",
  [400] = "Bad Request", [403] = "Forbidden", [404] = "Not Found",
  [405] = "Method Not Allowed", [409] = "Conflict",
  [413] = "Payload Too Large", [500] = "Internal Server Error",
}

http.mime = {
  html = "text/html; charset=utf-8", htm = "text/html; charset=utf-8",
  js = "text/javascript; charset=utf-8", mjs = "text/javascript; charset=utf-8",
  css = "text/css; charset=utf-8", json = "application/json",
  png = "image/png", ico = "image/x-icon", svg = "image/svg+xml", pdf = "application/pdf",
  txt = "text/plain; charset=utf-8", woff2 = "font/woff2",
}

local server = nil
local conns = {}      -- socket -> connection state
local handler = nil

local function new_conn(sock)
  return {
    sock = sock,
    inbuf = "",
    outbuf = {},
    outpos = 1,
    state = "head",   -- head, body, respond, stream, closing
    last = ide.clock_ms(),
  }
end

local function queue(c, data)
  if data and #data > 0 then
    c.outbuf[#c.outbuf + 1] = data
  end
end

local function build_head(status, headers)
  local lines = { string.format("HTTP/1.1 %d %s", status,
                                status_text[status] or "Unknown") }
  for k, v in pairs(headers) do
    lines[#lines + 1] = k .. ": " .. v
  end
  return table.concat(lines, "\r\n") .. "\r\n\r\n"
end

local function send_response(c, resp)
  local headers = resp.headers or {}
  headers["Cache-Control"] = headers["Cache-Control"] or "no-store"
  headers["X-Content-Type-Options"] = "nosniff"
  if resp.stream then
    headers["Content-Type"] = headers["Content-Type"] or "text/event-stream"
    headers["Connection"] = "keep-alive"
    queue(c, build_head(resp.status or 200, headers))
    c.state = "stream"
    c.on_close = resp.on_close
    if resp.on_open then resp.on_open(c) end
    return
  end
  local body = resp.body or ""
  headers["Content-Length"] = tostring(#body)
  headers["Connection"] = "close"
  headers["Content-Type"] = headers["Content-Type"] or "text/plain; charset=utf-8"
  queue(c, build_head(resp.status or 200, headers))
  if c.req and c.req.method ~= "HEAD" then queue(c, body) end
  c.state = "closing"
end

-- helpers for handlers

function http.json_response(value, status)
  return {
    status = status or 200,
    headers = { ["Content-Type"] = "application/json" },
    body = util.json.encode(value),
  }
end

function http.error_response(status, msg)
  return http.json_response({ error = msg or status_text[status] }, status)
end

-- write to a stream connection (returns false if it has closed)
function http.stream_write(c, data)
  if c.state ~= "stream" then return false end
  queue(c, data)
  return true
end

-- send one Server-Sent Event
function http.sse(c, event, data)
  local lines = {}
  if event then lines[#lines + 1] = "event: " .. event end
  local text = type(data) == "string" and data or util.json.encode(data)
  for line in (text .. "\n"):gmatch("(.-)\n") do
    lines[#lines + 1] = "data: " .. line
  end
  return http.stream_write(c, table.concat(lines, "\n") .. "\n\n")
end

function http.stream_close(c)
  if c.state == "stream" then c.state = "closing" end
end

local function parse_head(c)
  local stop = c.inbuf:find("\r\n\r\n", 1, true)
  if not stop then
    if #c.inbuf > MAX_HEADER then
      c.req = { method = "GET" }
      send_response(c, http.error_response(413))
    end
    return false
  end
  local head = c.inbuf:sub(1, stop - 1)
  c.inbuf = c.inbuf:sub(stop + 4)
  local first = head:match("^([^\r\n]*)")
  local method, target, version = first:match("^(%u+) (%S+) HTTP/(%d%.%d)$")
  if not method then
    c.req = { method = "GET" }
    send_response(c, http.error_response(400))
    return false
  end
  local req = { method = method, target = target, headers = {} }
  for line in head:gmatch("\r\n([^\r\n]*)") do
    local k, v = line:match("^([^:]+):%s*(.-)%s*$")
    if k then req.headers[k:lower()] = v end
  end
  local path, query = target:match("^([^?#]*)%??([^#]*)")
  req.path = util.url_decode((path:gsub("+", "%%2B")))
  req.query = util.parse_query(query)
  c.req = req
  local len = tonumber(req.headers["content-length"] or "0") or 0
  if req.headers["transfer-encoding"] then
    send_response(c, http.error_response(400, "chunked requests not supported"))
    return false
  end
  if len > MAX_BODY then
    send_response(c, http.error_response(413))
    return false
  end
  req.length = len
  c.state = "body"
  return true
end

local function dispatch(c)
  local ok, resp = xpcall(handler, debug.traceback, c.req, c)
  if not ok then
    util.log("error handling %s %s: %s", c.req.method, c.req.target, resp)
    resp = http.error_response(500, "internal error")
  end
  send_response(c, resp or http.error_response(404))
end

local function on_readable(c)
  while true do
    local data, err = c.sock:recv()
    if data then
      c.last = ide.clock_ms()
      if c.state == "head" or c.state == "body" then
        c.inbuf = c.inbuf .. data
      end
      -- data on other states (e.g. a stream) is ignored
    elseif err == "wouldblock" then
      break
    else
      c.state = "dead"
      return
    end
  end
  if c.state == "head" then parse_head(c) end
  if c.state == "body" and #c.inbuf >= c.req.length then
    c.req.body = c.inbuf:sub(1, c.req.length)
    c.inbuf = ""
    c.state = "respond"
    dispatch(c)
  end
end

local function flush(c)
  while #c.outbuf > 0 do
    local chunk = c.outbuf[1]
    local n, err = c.sock:send(chunk:sub(c.outpos))
    if not n then
      if err ~= "wouldblock" then c.state = "dead" end
      return
    end
    c.outpos = c.outpos + n
    if c.outpos > #chunk then
      table.remove(c.outbuf, 1)
      c.outpos = 1
    else
      return
    end
  end
  if c.state == "closing" then c.state = "dead" end
end

local function close_conn(c)
  if c.on_close then
    local cb = c.on_close
    c.on_close = nil
    pcall(cb, c)
  end
  c.sock:close()
  conns[c.sock] = nil
end

function http.listen(host, port, request_handler)
  local err
  server, err = ide.listen(host, port)
  if not server then return nil, err end
  handler = request_handler
  return true
end

-- run one pass of the event loop, waiting up to timeout_ms
function http.poll(timeout_ms)
  local rlist, wlist = { server }, {}
  for sock, c in pairs(conns) do
    if c.state == "head" or c.state == "body" or c.state == "stream" then
      rlist[#rlist + 1] = sock
    end
    if #c.outbuf > 0 then wlist[#wlist + 1] = sock end
  end
  local readable, writable = ide.select(rlist, wlist, timeout_ms)
  for _, sock in ipairs(readable) do
    if sock == server then
      while true do
        local client = server:accept()
        if not client then break end
        conns[client] = new_conn(client)
      end
    elseif conns[sock] then
      on_readable(conns[sock])
    end
  end
  local now = ide.clock_ms()
  for sock, c in pairs(conns) do
    if c.state ~= "dead" and (#c.outbuf > 0 or c.state == "closing") then
      flush(c)
    end
    if c.state ~= "stream" and c.state ~= "dead" and now - c.last > IDLE_TIMEOUT then
      c.state = "dead"
    end
    if c.state == "dead" then close_conn(c) end
  end
end

function http.close()
  for _, c in pairs(conns) do close_conn(c) end
  if server then server:close() end
end

return http
