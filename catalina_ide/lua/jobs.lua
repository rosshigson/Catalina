-- jobs.lua - running commands (compile, link, payload ...) for the IDE.
--
-- Each job runs one shell command. Its output is kept in a buffer and
-- sent to every browser that is watching it, as Server-Sent Events:
--    event "output"  data { text = "..." }
--    event "exit"    data { code = n, elapsed_ms = n }
-- A job that runs "in a terminal" is started in a separate terminal
-- window and its output is not captured.

local ide = require "ide"
local util = require "util"
local http = require "http"

local jobs = {}

local list = {}        -- id -> job
local order = {}       -- ids, oldest first
local next_id = 1
local MAX_KEEP = 20    -- finished jobs to remember
local MAX_OUTPUT = 4 * 1024 * 1024

local function notify(job, event, data)
  for c in pairs(job.watchers) do
    if not http.sse(c, event, data) then job.watchers[c] = nil end
  end
end

local function prune()
  while #order > MAX_KEEP do
    local id = order[1]
    local job = list[id]
    if job and job.running then break end
    table.remove(order, 1)
    list[id] = nil
  end
end

-- start a job. spec = { command=, dir=, label=, terminal=bool,
-- terminal_command= }
function jobs.start(spec)
  local cmd = spec.command
  if spec.terminal then
    cmd = spec.terminal_command
  end
  local proc, err = ide.spawn(cmd, spec.dir)
  if not proc then return nil, err end
  local job = {
    id = next_id,
    label = spec.label or "",
    command = spec.command,
    dir = spec.dir,
    terminal = spec.terminal or false,
    proc = proc,
    running = true,
    output = {},
    size = 0,
    started = ide.clock_ms(),
    watchers = {},
  }
  next_id = next_id + 1
  list[job.id] = job
  order[#order + 1] = job.id
  prune()
  util.log("job %d: %s (in %s)", job.id, cmd, spec.dir or ".")
  return job
end

local function add_output(job, text)
  if job.size < MAX_OUTPUT then
    job.output[#job.output + 1] = text
    job.size = job.size + #text
    if job.size >= MAX_OUTPUT then
      local msg = "\n[output truncated]\n"
      job.output[#job.output + 1] = msg
      text = text .. msg
    end
    notify(job, "output", { text = text })
  end
end

-- called from the main loop: read output and check for exits
function jobs.poll()
  for _, id in ipairs(order) do
    local job = list[id]
    if job and job.running then
      -- read whatever output is available
      for _ = 1, 16 do
        local data = job.proc:read()
        if data == nil then
          job.eof = true
          break
        elseif data == "" then
          break
        end
        add_output(job, data)
      end
      local code = job.proc:status()
      if code ~= nil then
        -- some programs (e.g. a terminal started by a script) can keep
        -- the output pipe open, so stop waiting soon after the exit
        job.exited_at = job.exited_at or ide.clock_ms()
        if job.eof or ide.clock_ms() - job.exited_at > 500 then
          job.running = false
          job.code = code
          job.elapsed = ide.clock_ms() - job.started
          notify(job, "exit", { code = code, elapsed_ms = job.elapsed })
          for c in pairs(job.watchers) do http.stream_close(c) end
          job.watchers = {}
          util.log("job %d: exit code %d", job.id, code)
        end
      end
    end
  end
end

function jobs.get(id)
  return list[tonumber(id)]
end

function jobs.kill(id)
  local job = list[tonumber(id)]
  if not job then return false end
  if job.running then job.proc:kill() end
  return true
end

function jobs.info(job)
  return {
    id = job.id,
    label = job.label,
    command = job.command,
    dir = job.dir,
    terminal = job.terminal,
    running = job.running,
    code = job.code,
    elapsed_ms = job.elapsed,
  }
end

function jobs.all()
  local t = util.json.array()
  for _, id in ipairs(order) do
    if list[id] then t[#t + 1] = jobs.info(list[id]) end
  end
  return t
end

-- a streaming HTTP response that replays the output so far, then
-- follows the job until it ends
function jobs.watch(job)
  return {
    stream = true,
    on_open = function(c)
      http.sse(c, "start", jobs.info(job))
      local text = table.concat(job.output)
      if #text > 0 then http.sse(c, "output", { text = text }) end
      if job.running then
        job.watchers[c] = true
      else
        http.sse(c, "exit", { code = job.code, elapsed_ms = job.elapsed })
        http.stream_close(c)
      end
    end,
    on_close = function(c)
      job.watchers[c] = nil
    end,
  }
end

function jobs.kill_all()
  for _, job in pairs(list) do
    if job.running and not job.terminal then job.proc:kill() end
  end
end

return jobs
