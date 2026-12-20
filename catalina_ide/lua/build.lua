-- build.lua - Geany-style build menu for the Catalina IDE.
--
-- The menu has three groups of commands, as in Geany:
--    FT  commands for the current (C) file: compile, build, link ...
--    NF  commands independent of the file type: make ...
--    EX  execute commands: download with payload, debug, terminals ...
-- Each command has a label (LB), a command (CM) and a working directory
-- (WD), exactly like the [build-menu] keys in Geany's filetypes.c and
-- in .geany project files. The defaults below are the ones Catalina's
-- Geany uses. They can be overridden by the user's preferences and by
-- the [build-menu] group of the project, using the same keys.
--
-- The IDE adds one key that Geany does not have: TM, which is "true"
-- when a command must run in its own terminal window (because it is
-- interactive) instead of the IDE's message pane.
--
-- Placeholders (substituted in this order, as in Geany):
--    %f  file name, with extension         %d  directory of the file
--    %e  file name, without extension      %l  current line number
--    %o  project options (newlines become spaces)
--    %b  project baud rate (115200 if empty)
--    %n  project name                      %x  project loader options
--    %p  project base directory (falls back to %d with no project)

local ide = require "ide"
local util = require "util"

local build = {}

build.groups = { "FT", "NF", "EX" }
build.group_size = { FT = 6, NF = 4, EX = 6 }

local linux_menu = {
  FT_00_LB = "_Compile File",     FT_00_CM = 'catalina %o -c "%d/%f"',   FT_00_WD = "%p",
  FT_01_LB = "_Build File",       FT_01_CM = 'catalina %o "%d/%f" -o "%e"', FT_01_WD = "%p",
  FT_02_LB = "Compile _All",      FT_02_CM = "catalina -c %o *.c",       FT_02_WD = "%p",
  FT_03_LB = "_Link ",            FT_03_CM = 'catalina %o *.o -o "%e"',  FT_03_WD = "%p",
  FT_04_LB = "Clea_n",
  FT_04_CM = 'rm -f "%e" *.binary *.eeprom *.bin *.debug *.dbg *.lst *.o *.s',
  FT_04_WD = "%p",
  NF_00_LB = "_Make",             NF_00_CM = 'make -C "%p" "%n" CATALINA_OPTIONS="%o" ', NF_00_WD = "%p",
  NF_01_LB = "Make (Custom _Target...)", NF_01_CM = 'make -C "%p" CATALINA_OPTIONS="%o" ', NF_01_WD = "%p",
  EX_00_LB = "Download and _Execute",  EX_00_CM = 'payload %x "%p/%e" -b%b ',  EX_00_WD = "%p",
  EX_01_LB = "Download and _Interact", EX_01_CM = 'payloadi %x "%p/%e" -b%b ', EX_01_WD = "%p",
  EX_01_TM = "true",
  EX_02_LB = "_Debug with BlackBox",   EX_02_CM = 'blackbox "%p/%e"',  EX_02_WD = "%p",
  EX_02_TM = "true",
  EX_03_LB = "Build _Utilities",       EX_03_CM = "build_utilities ",  EX_03_WD = "%p",
  EX_03_TM = "true",
  EX_04_LB = "Build C_atalyst",        EX_04_CM = "build_catalyst ",   EX_04_WD = "",
  EX_04_TM = "true",
  EX_05_LB = "Catalina Command _Line",
  EX_05_CM = "bash --init-file $LCCDIR/use_catalina", EX_05_WD = "%p",
  EX_05_TM = "true",
}

local windows_menu = {
  FT_00_LB = "_Compile File",     FT_00_CM = 'catalina %o -c "%d\\%f"',  FT_00_WD = "%p",
  FT_01_LB = "_Build File",       FT_01_CM = 'catalina %o "%d\\%f" -o "%e"', FT_01_WD = "%p",
  FT_02_LB = "Compile _All",      FT_02_CM = "catalina -c %o *.c",       FT_02_WD = "%p",
  FT_03_LB = "_Link All",         FT_03_CM = 'catalina %o *.obj -o "%e"', FT_03_WD = "%p",
  FT_04_LB = "Clea_n",
  FT_04_CM = 'cmd.exe /c "del /f /q %e *.binary *.eeprom *.bin *.debug *.dbg *.lst *.obj *.s"',
  FT_04_WD = "%p",
  NF_00_LB = "_Make",             NF_00_CM = 'make -C "%p" "%n" CATALINA_OPTIONS="%o" ', NF_00_WD = "%p",
  NF_01_LB = "Make (Custom _Target...)", NF_01_CM = 'make -C "%p" CATALINA_OPTIONS="%o" ', NF_01_WD = "%p",
  EX_00_LB = "Download and _Execute",  EX_00_CM = 'payload %x "%p\\%e" -b%b ',  EX_00_WD = "%p",
  EX_01_LB = "Download and _Interact", EX_01_CM = 'payloadi %x "%p\\%e" -b%b ', EX_01_WD = "%p",
  EX_01_TM = "true",
  EX_02_LB = "_Debug with BlackBox",   EX_02_CM = 'blackbox "%p\\%e"',  EX_02_WD = "%p",
  EX_02_TM = "true",
  EX_03_LB = "Build _Utilities",       EX_03_CM = "build_utilities ",  EX_03_WD = "%p",
  EX_03_TM = "true",
  EX_04_LB = "Build C_atalyst",        EX_04_CM = "build_catalyst ",   EX_04_WD = "",
  EX_04_TM = "true",
  EX_05_LB = "Catalina Command _Line",
  EX_05_CM = 'cmd.exe /k "call "%LCCDIR%"\\use_catalina && cd %p"', EX_05_WD = "",
  EX_05_TM = "true",
}

function build.defaults()
  return util.copy(util.windows and windows_menu or linux_menu)
end

-- How to start a command in its own terminal window. %c is replaced by
-- the path of a script (a .bat file on Windows, a shell script on Linux)
-- that changes to the working directory, runs the command, and waits
-- for a key before closing.
function build.default_terminal()
  if util.windows then
    return 'start "Catalina" cmd.exe /c "%c"'
  end
  return 'x-terminal-emulator -e "/bin/sh %c"'
end

-- merge menus: later tables override earlier ones, key by key. A project
-- file may also use C-specific keys (CFT_00_CM), as Geany writes them.
function build.merge(...)
  local menu = {}
  for i = 1, select("#", ...) do
    local t = select(i, ...)
    if t then
      for k, v in pairs(t) do
        local key = k:match("^C(FT_%d%d_%u%u)$") or k
        if key:match("^%u%u_%d%d_%u%u$") then menu[key] = v end
      end
    end
  end
  return menu
end

-- the menu as a list for the browser
function build.describe(menu)
  local out = util.json.array()
  for _, g in ipairs(build.groups) do
    for i = 0, build.group_size[g] - 1 do
      local key = string.format("%s_%02d", g, i)
      local label = menu[key .. "_LB"] or ""
      local cmd = menu[key .. "_CM"] or ""
      if label ~= "" or cmd ~= "" then
        out[#out + 1] = {
          id = key,
          group = g,
          index = i,
          label = label,
          command = cmd,
          dir = menu[key .. "_WD"] or "",
          terminal = menu[key .. "_TM"] == "true",
        }
      end
    end
  end
  return out
end

local function replace_all(s, pat, rep)
  if rep == nil then return s end
  return (s:gsub(pat:gsub("%%", "%%%%"), (rep:gsub("%%", "%%%%"))))
end

-- substitute the placeholders in s
-- ctx = { file = abs path or nil, line = n, project = project or nil }
function build.substitute(s, ctx)
  local file = ctx.file
  local proj = ctx.project
  if file then
    s = replace_all(s, "%f", util.basename(file))
    s = replace_all(s, "%d", util.native(util.dirname(file)))
    s = replace_all(s, "%e", util.stem(file))
  end
  s = replace_all(s, "%l", tostring(ctx.line or 1))
  local options = proj and proj.options or ""
  options = options:gsub("\r\n", "\n"):gsub("\n", " ")
  s = replace_all(s, "%o", options)
  local baud = proj and proj.baudrate or ""
  if baud == "" then baud = "115200" end
  s = replace_all(s, "%b", baud)
  if proj and proj.name and proj.name ~= "" then
    s = replace_all(s, "%n", proj.name)
  end
  s = replace_all(s, "%x", proj and proj.loader or "")
  local base = nil
  if proj and proj.base_dir then
    base = proj.base_dir
  elseif file then
    base = util.dirname(file)
  end
  if base then s = replace_all(s, "%p", util.native(base)) end
  return s
end

-- write the script that a terminal window runs
local function terminal_script(dir, command, tmpdir)
  util.mkdirs(tmpdir)
  local name = string.format("run_%s", ide.random_hex(6))
  local path, text
  if util.windows then
    path = util.join(tmpdir, name .. ".bat")
    text = table.concat({
      "@echo off",
      dir and dir ~= "" and string.format('cd /d "%s"', util.native(dir)) or "",
      command,
      "echo.",
      "pause",
      string.format('del "%s" >nul 2>&1', util.native(path)),
      "",
    }, "\r\n")
  else
    path = util.join(tmpdir, name .. ".sh")
    text = table.concat({
      "#!/bin/sh",
      string.format("rm -f '%s'", path),
      dir and dir ~= "" and string.format("cd '%s' || exit 1", dir:gsub("'", "'\\''")) or "",
      command,
      "echo",
      "printf 'Press Enter to close this window...'",
      "read x",
      "",
    }, "\n")
  end
  local ok, err = util.write_file(path, text)
  if not ok then return nil, err end
  return path
end

-- Work out everything needed to run menu item `id` (e.g. "FT_00").
-- Returns a job spec for jobs.start(), or nil and an error.
-- opts = { menu=, file=, line=, project=, extra=, terminal_template=,
--          tmpdir= }
function build.prepare(id, opts)
  local menu = opts.menu
  local cmd = menu[id .. "_CM"]
  if cmd == nil or cmd == "" then
    return nil, "no command for " .. id
  end
  if cmd:find("%f", 1, true) or cmd:find("%e", 1, true) or cmd:find("%d", 1, true) then
    if not opts.file then
      return nil, "this command needs an open file"
    end
  end
  local ctx = { file = opts.file, line = opts.line, project = opts.project }
  cmd = build.substitute(cmd, ctx)
  if opts.extra and opts.extra ~= "" then
    cmd = cmd .. " " .. opts.extra
  end
  local dir = menu[id .. "_WD"] or ""
  if dir ~= "" then
    dir = build.substitute(dir, ctx)
  end
  if dir == "" then
    -- Geany runs commands in the file's directory by default
    if opts.file then
      dir = util.dirname(opts.file)
    elseif opts.project and opts.project.base_dir then
      dir = opts.project.base_dir
    end
  end
  local spec = {
    label = (menu[id .. "_LB"] or id):gsub("_", ""),
    command = cmd,
    dir = dir ~= "" and util.native(dir) or nil,
    terminal = menu[id .. "_TM"] == "true",
  }
  if spec.terminal then
    local script, err = terminal_script(dir, cmd, opts.tmpdir)
    if not script then return nil, "cannot write terminal script: " .. tostring(err) end
    local template = opts.terminal_template or build.default_terminal()
    spec.terminal_command = replace_all(template, "%c", util.native(script))
  end
  return spec
end

return build
