# Catalina IDE (browser-based)

A browser-based IDE for Catalina, modelled on Catalina's version of Geany.
It runs a small server on your own computer, and you use it from Firefox
or Chrome. The server uses your local copy of Catalina to compile programs,
and `payload` to download them to a Propeller connected by USB.

It is built by `source/build_binaries` (and `build_all`) with the other
Catalina binaries, and installed as `bin/catalina_ide_host`. Start it with
`catalina_ide` (or the "Catalina Browser IDE" shortcut).

## Using the front end

The window is laid out like Geany: menus and a toolbar at the top, a
sidebar (Project files, a file browser and Symbols), tabbed documents
with line numbers and syntax highlighting (C, PASM, Lua), the message
window (Compiler output and Messages) and a status bar.

- **Project → Properties** sets the Catalina options, baud rate and
  loader (as on Geany's Catalina tab), and the build commands.
- **Project → Add Current File / Add Files…** adds files to the project.
  The list is kept in a `[project-files]` group of the `.geany` file,
  which Geany ignores. The files open in tabs are saved in `[files]`,
  as Geany does.
- **Build** has the commands from the project (F8 compile, F9 build,
  Shift+F9 make, F5 download and execute). Compiler messages that name
  a file and line can be clicked to go there, and are marked in the
  editor's gutter. F4 and Shift+F4 step through them.
- **View** has the colour scheme (light or dark), the editor font, the
  toolbar style (icons with text, or icons only), and switches for line
  numbers, the fold margin, white space, the current line highlight and
  the long line marker. **Document** has line wrapping, auto-closing of
  brackets, the indent type and width, the tab width and the long line
  column. **Edit → Preferences** has all of these in one place, plus the
  terminal command. They are saved in the preferences file.
- **The toolbar** has Geany's search box (Enter finds the next match,
  Shift+Enter the previous one) and go-to-line box. Everything after the
  file buttons can be changed with **View → Toolbar → Customize
  Toolbar…**: any Build menu command, other commands (Stop, Properties,
  Preferences, Find, Reload, projects, zoom, theme and so on), the two
  boxes and separators, each with its own label and icon. This is saved
  in the preferences file.
- **File → Quit** stops the server.

## Running it

    catalina_ide [options] [project | file | directory]

| Option    | Meaning                                                     |
|-----------|-------------------------------------------------------------|
| `-p port` | port to listen on (default 8077, or the next free one)      |
| `-n`      | do not open a browser                                       |
| `-L dir`  | folder holding the Lua scripts (the launch script sets it)  |
| `-h`      | show help                                                   |

As with `catalina_geany`, `catalina_ide hello_world` opens
`hello_world.geany` if it exists. The server prints its address (for
example `http://127.0.0.1:8077/`) and opens it in your browser. Stop the
server with Ctrl+C.

The server only listens on 127.0.0.1, and only answers pages that it
served itself: every API call needs a random token that is generated each
time the server starts, and the `Host` and `Origin` headers must name the
server. This stops other web sites from using it to run commands.

## Projects

The IDE reads and writes Geany's `.geany` project files, so a project can
be used from either Geany or the IDE. These project fields are used, with
the same meaning as in Catalina's Geany:

| Field      | Placeholder | Meaning                                      |
|------------|-------------|----------------------------------------------|
| `name`     | `%n`        | project name                                 |
| `options`  | `%o`        | Catalina options (one or more lines)         |
| `baudrate` | `%b`        | baud rate for payload (115200 if empty)      |
| `loader`   | `%x`        | extra payload options                        |
| `base_path`| `%p`        | project folder                               |

Other groups and keys in the file are kept unchanged when the IDE saves it.

## Build commands

The Build menu works like Geany's. Commands are in three groups: `FT`
(for the current C file), `NF` (independent of file type, e.g. make) and
`EX` (execute: payload, BlackBox, terminals). Each has a label (`_LB`),
command (`_CM`) and working directory (`_WD`), using the same keys as the
`[build-menu]` group in Geany's `filetypes.c` and in `.geany` files. The
defaults are the ones in Catalina's Geany (see `lua/build.lua`). They can
be changed per user (in the preferences file) and per project (in the
`[build-menu]` group of the `.geany` file, e.g. `EX_00_CM=...`).

Placeholders: `%f` file name, `%e` file name without extension, `%d`
file's directory, `%l` line number, `%o`, `%b`, `%n`, `%x` and `%p` as
above.

The IDE adds one key: `_TM=true` runs a command in its own terminal
window instead of the IDE's message pane. This is needed for interactive
programs such as `payloadi`, `blackbox` and the Catalina command line.
The terminal used is set by the `terminal` preference, where `%c` is the
script to run:

- Windows default: `start "Catalina" cmd.exe /c "%c"`
- Linux default: `x-terminal-emulator -e "/bin/sh %c"`

Payload's `-I` option, which runs an external terminal emulator (such
as `vt100`, which starts Comms on Windows and minicom on Linux), works
from the message pane on Windows. On Linux, minicom needs a terminal, so
a command that uses `-Ivt100` should have `_TM=true`.

## Using a simulator instead of a board

The IDE does not talk to the Propeller itself: everything that touches the
hardware is an `EX` build command (by default `payload`, `payloadi` and
`blackbox`). To use a simulated Propeller, such as a future Propeller Bench
add-on, change those commands in Project -> Properties -> Build (for one
project) or in the `build_menu` preference (for all projects). No change to
the IDE is needed.

## Preferences

Preferences are kept in `prefs.json` in `%APPDATA%\catalina_ide` (Windows)
or `~/.config/catalina_ide` (Linux).

## How it is built

- `source/catalina_ide/ide_host.c` is a small C program that embeds the
  Lua 5.4.8 that payload already uses, and adds sockets, process control
  and directory listing, which standard Lua lacks. It builds with gcc on
  Linux and MinGW on Windows (`build_all` / `build_all.bat` in that
  folder), and installs as `bin/catalina_ide_host`.
- `catalina_ide/lua/` holds the server, in Lua: `main.lua` (start up),
  `http.lua` (HTTP server), `api.lua` (the API), `jobs.lua` (running
  commands), `build.lua` (build menu), `project.lua` (`.geany` files) and
  `util.lua` (JSON, INI files, paths).
- `catalina_ide/www/` holds the browser front end: `index.html`,
  `app.js` and `app.css`, and `codemirror.js`, a bundle of the CodeMirror
  6 editor with C, PASM and Lua support. The bundle is built from
  `source/catalina_ide/editor` (`npm install && npm run build`) and is
  committed, so building Catalina does not need Node.js.

## Licences

The IDE is part of Catalina and is distributed on the same terms. It
contains no code from Geany: it follows Geany's layout and reads and
writes Geany's `.geany` project file format. It includes:

- Lua 5.4.8 (MIT licence, Copyright (C) 1994-2025 Lua.org, PUC-Rio),
  compiled into `catalina_ide_host` from `source/catalina/lua-5.4.8`.
- CodeMirror 6 and its dependencies (MIT licence), bundled in
  `www/codemirror.js`; see `www/LICENSE-codemirror.txt`.

## API

All calls are under `/api/`, use JSON, and need the `X-IDE-Token` header
(or a `token` query parameter, for `EventSource`).

| Call | Purpose |
|------|---------|
| `GET /api/info` | version, platform, LCCDIR, start folder, file to open |
| `GET/PUT /api/prefs` | read or change preferences |
| `GET /api/dir?path=` | list a folder |
| `GET /api/file?path=` | read a file (returns `content` and `mtime`) |
| `PUT /api/file` | save `{path, content, mtime?, force?}`; 409 if changed on disk |
| `POST /api/mkdir` | create a folder `{path}` |
| `GET /api/project?path=` | open a `.geany` project |
| `POST /api/project` | create a project `{path, name, options, ...}` |
| `PUT /api/project` | save project settings `{file, options, build_menu, files, ...}` |
| `GET /api/build/menu?project=` | the build menu, merged with the project's |
| `POST /api/build/run` | run a menu item `{id: "FT_01", project, file, line, extra}` |
| `POST /api/run` | run any command `{command, dir, terminal, project, file}` |
| `GET /api/jobs` | recent jobs |
| `GET /api/jobs/<id>/events` | follow a job's output (Server-Sent Events: `start`, `output`, `exit`) |
| `POST /api/jobs/<id>/kill` | stop a job |
| `POST /api/shutdown` | stop the server |
