// app.js - the Catalina IDE front end.
//
// Layout and behaviour follow Catalina's Geany: menus, a toolbar, a
// sidebar (project files, file browser, symbols), tabbed documents, a
// message window (compiler output and messages) and a status bar. The
// server API is described in catalina_ide/README.md.

"use strict";

const CE = window.CatalinaEditor;
const TOKEN = document.querySelector('meta[name="ide-token"]').content;

const $ = (id) => document.getElementById(id);

function el(tag, attrs, ...children) {
  const e = document.createElement(tag);
  if (attrs) {
    for (const [k, v] of Object.entries(attrs)) {
      if (v === undefined || v === null || v === false) continue;
      if (k === "class") e.className = v;
      else if (k === "text") e.textContent = v;
      else if (k.startsWith("on")) e.addEventListener(k.slice(2), v);
      else if (k === "value") e.value = v;
      else if (k === "checked") e.checked = !!v;
      else e.setAttribute(k, v === true ? "" : v);
    }
  }
  for (const c of children.flat()) {
    if (c === null || c === undefined || c === false) continue;
    e.appendChild(typeof c === "string" ? document.createTextNode(c) : c);
  }
  return e;
}

// ---------------------------------------------------------------------
// server API
// ---------------------------------------------------------------------

async function api(method, path, body) {
  const opts = { method, headers: { "X-IDE-Token": TOKEN } };
  if (body !== undefined) {
    opts.headers["Content-Type"] = "application/json";
    opts.body = JSON.stringify(body);
  }
  let r;
  try {
    r = await fetch(path, opts);
  } catch (e) {
    throw new Error("cannot reach the IDE server (is catalina_ide still running?)");
  }
  let data = {};
  try { data = await r.json(); } catch (e) { /* empty */ }
  if (!r.ok) {
    const err = new Error(data.error || r.statusText);
    err.status = r.status;
    err.data = data;
    throw err;
  }
  return data;
}

const q = encodeURIComponent;

// ---------------------------------------------------------------------
// state
// ---------------------------------------------------------------------

const S = {
  info: null,
  prefs: null,
  project: null,        // as returned by the server
  menu: [],             // build menu items
  docs: [],             // open documents
  active: null,         // the active document
  nextDocId: 1,
  job: null,            // the running job { id, source }
  lastMarkers: new Map(), // path -> [{line, severity, message}]
  filesDir: null,
  selectedMember: null,
  settings: null,       // editor settings (see CatalinaEditor.defaultSettings)
  ui: { toolbar: "both" }, // "both" (icons and labels) or "icons"
};

let view = null;        // the single CodeMirror view

// ---------------------------------------------------------------------
// paths
// ---------------------------------------------------------------------

const norm = (p) => (p || "").replace(/\\/g, "/");
const basename = (p) => norm(p).split("/").pop();
function dirname(p) {
  const n = norm(p);
  const i = n.lastIndexOf("/");
  if (i < 0) return ".";
  if (i === 0) return "/";
  const d = n.slice(0, i);
  return /^[A-Za-z]:$/.test(d) ? d + "/" : d;
}
// remove "." and ".." parts from a path, so that "dir/./x.h" and
// "dir/sub/../x.h" are both seen as "dir/x.h"
function cleanPath(p) {
  p = norm(p);
  const m = p.match(/^([A-Za-z]:)?\//);
  const root = m ? m[0] : "";
  const out = [];
  for (const part of p.slice(root.length).split("/")) {
    if (part === "" || part === ".") continue;
    if (part === ".." && out.length && out[out.length - 1] !== "..") out.pop();
    else if (part !== ".." || !root) out.push(part);
  }
  const r = root + out.join("/");
  return r || (root ? root : ".");
}
function join(a, b) {
  if (/^([A-Za-z]:)?\//.test(norm(b))) return cleanPath(b);
  a = norm(a);
  return cleanPath(a.endsWith("/") ? a + b : a + "/" + b);
}
const isAbs = (p) => /^([A-Za-z]:)?\//.test(norm(p));
function samePath(a, b) {
  a = norm(a); b = norm(b);
  if (S.info && S.info.platform === "windows") return a.toLowerCase() === b.toLowerCase();
  return a === b;
}
function relPath(p, base) {
  p = norm(p); base = norm(base);
  const prefix = base.endsWith("/") ? base : base + "/";
  if (S.info && S.info.platform === "windows") {
    if (p.toLowerCase().startsWith(prefix.toLowerCase())) return p.slice(prefix.length);
  } else if (p.startsWith(prefix)) {
    return p.slice(prefix.length);
  }
  return p;
}
function nativePath(p) {
  return S.info && S.info.platform === "windows" ? norm(p).replace(/\//g, "\\") : norm(p);
}

// ---------------------------------------------------------------------
// messages and output
// ---------------------------------------------------------------------

function showBottom(pane) {
  for (const b of $("bottom-tabs").querySelectorAll("button[data-pane]")) {
    b.classList.toggle("active", b.dataset.pane === pane);
  }
  for (const p of ["compiler", "messages"]) {
    $("pane-" + p).classList.toggle("active", p === pane);
  }
  if ($("bottom").classList.contains("hidden")) toggleBottom(true);
}

function message(text, cls) {
  const pane = $("pane-messages");
  const line = el("div", { class: cls || null },
    new Date().toLocaleTimeString() + ": " + text);
  pane.appendChild(line);
  pane.scrollTop = pane.scrollHeight;
}

function errorMessage(text) {
  message(text, "err");
  showBottom("messages");
}

// compiler output: lines are parsed for file:line references
// file:line[:col][:] message, optionally after a program name such as
// "cpp: " (Catalina's preprocessor) or "main.c: " (lcc, for an included file)
const ERROR_RE = /^(?:[\w.+-]+:\s+)*((?:[A-Za-z]:)?[^:\n]*?[^:\s\n][^:\n]*?\.[A-Za-z0-9]+):(\d+)(?::(\d+))?(?::|\s|$)\s*(.*)$/;
const LCC_RE = /^(?:catalina:\s*)?(?:error|warning)?[: ]*(?:file\s+)?"?([^"\s]+\.[A-Za-z0-9]+)"?,?\s+line\s+(\d+):?\s*(.*)$/i;

const compiler = {
  partial: "",
  dir: null,
  markers: new Map(),
  pane: () => $("pane-compiler"),
  clear() {
    this.pane().textContent = "";
    this.partial = "";
    this.markers = new Map();
  },
  addRaw(text, cls) {
    const pane = this.pane();
    const atEnd = pane.scrollTop + pane.clientHeight >= pane.scrollHeight - 4;
    pane.appendChild(el("div", { class: cls || null }, text));
    if (atEnd) pane.scrollTop = pane.scrollHeight;
  },
  addLine(line) {
    let m = line.match(ERROR_RE);
    let file, lineNo, col, msg;
    if (m) { file = m[1]; lineNo = +m[2]; col = m[3] ? +m[3] : 1; msg = m[4]; }
    else if ((m = line.match(LCC_RE))) { file = m[1]; lineNo = +m[2]; col = 1; msg = m[3]; }
    if (!file || /^https?$/i.test(file)) {
      this.addRaw(line);
      return;
    }
    const path = isAbs(file) ? cleanPath(file) : join(this.dir || ".", file);
    const warn = /warning/i.test(line) && !/error/i.test(line);
    const div = el("div", {
      class: warn ? "warn" : "err",
      title: "Go to " + basename(path) + " line " + lineNo,
      onclick: () => openFile(path, { line: lineNo, col }),
    }, line);
    const pane = this.pane();
    const atEnd = pane.scrollTop + pane.clientHeight >= pane.scrollHeight - 4;
    pane.appendChild(div);
    if (atEnd) pane.scrollTop = pane.scrollHeight;
    const key = norm(path);
    if (!this.markers.has(key)) this.markers.set(key, []);
    this.markers.get(key).push({ line: lineNo, severity: warn ? "warning" : "error", message: msg || line });
  },
  addText(text) {
    text = this.partial + text.replace(/\r\n/g, "\n").replace(/\r/g, "\n");
    const lines = text.split("\n");
    this.partial = lines.pop();
    for (const l of lines) this.addLine(l);
  },
  finish() {
    if (this.partial) { this.addLine(this.partial); this.partial = ""; }
    S.lastMarkers = this.markers;
    applyMarkers();
  },
};

function applyMarkers() {
  if (!view || !S.active) return;
  const marks = S.active.path ? (findMarkers(S.active.path) || []) : [];
  CE.setMarkers(view, marks);
}

function findMarkers(path) {
  for (const [k, v] of S.lastMarkers) if (samePath(k, path)) return v;
  return null;
}

// ---------------------------------------------------------------------
// documents
// ---------------------------------------------------------------------

function newDocState(text, lang) {
  return CE.createState(text, lang, S.settings);
}

// ---------------------------------------------------------------------
// settings: theme, font, editor options
// ---------------------------------------------------------------------

function applyTheme() {
  document.documentElement.dataset.theme = S.settings.theme === "dark" ? "dark" : "light";
  $("toolbar").classList.toggle("icons-only", S.ui.toolbar === "icons");
}

// change one or more settings, apply them everywhere and save them
function setSettings(changes) {
  Object.assign(S.settings, changes);
  applyTheme();
  if (view) {
    CE.reconfigure(view, S.settings);
    if (S.active) S.active.state = view.state;
  }
  for (const doc of S.docs) {
    if (doc !== S.active) doc.state = CE.applySettings(doc.state, S.settings);
  }
  savePrefsSoon();
}

function setUi(changes) {
  Object.assign(S.ui, changes);
  applyTheme();
  savePrefsSoon();
}

let prefsTimer = null;
function savePrefsSoon() {
  clearTimeout(prefsTimer);
  prefsTimer = setTimeout(() => {
    api("PUT", "/api/prefs", { editor: S.settings, ui: S.ui }).catch((e) =>
      errorMessage("Cannot save preferences: " + e.message));
  }, 500);
}

const FONT_CHOICES = [
  "Consolas", "Cascadia Mono", "Cascadia Code", "Courier New", "Lucida Console",
  "DejaVu Sans Mono", "Liberation Mono", "Ubuntu Mono", "Noto Sans Mono",
  "Fira Code", "Fira Mono", "JetBrains Mono", "Source Code Pro", "Hack",
  "Inconsolata", "Menlo", "Monaco", "SF Mono",
];

// which of the fonts above are installed (by comparing text widths)
function installedFonts() {
  const ctx = document.createElement("canvas").getContext("2d");
  const text = "mmmmmmmmmmlllllliiiiiWW@#0O";
  const width = (font) => { ctx.font = "32px " + font; return ctx.measureText(text).width; };
  const bases = ["monospace", "serif", "sans-serif"];
  const baseWidths = bases.map(width);
  return FONT_CHOICES.filter((f) =>
    bases.some((b, i) => width(`"${f}", ${b}`) !== baseWidths[i]));
}

function findDoc(path) {
  return S.docs.find((d) => d.path && samePath(d.path, path));
}

function isDirty(doc) {
  const state = doc === S.active ? view.state : doc.state;
  return !state.doc.eq(doc.savedText);
}

function addDoc({ path, text, mtime }) {
  const name = path ? basename(path) : "untitled.c";
  const lang = CE.languageFor(name);
  const state = newDocState(text, lang);
  const doc = {
    id: S.nextDocId++, path, name, lang, state, mtime: mtime || null,
    savedText: state.doc, dirty: false,
  };
  S.docs.push(doc);
  return doc;
}

function activate(doc) {
  if (S.active && S.active !== doc) S.active.state = view.state;
  S.active = doc;
  if (doc) {
    view.setState(doc.state);
    applyMarkers();
  }
  renderTabs();
  updateChrome();
  refreshSymbols();
  if (doc) setTimeout(() => view.focus(), 0);
}

function renderTabs() {
  const bar = $("doc-tabs");
  bar.textContent = "";
  for (const doc of S.docs) {
    const tab = el("div", {
      class: "doc-tab" + (doc === S.active ? " active" : "") + (doc.dirty ? " dirty" : ""),
      title: doc.path ? nativePath(doc.path) : "Not saved yet",
      onmousedown: (e) => { if (e.button === 0) activate(doc); },
      onauxclick: (e) => { if (e.button === 1) closeDoc(doc); },
    },
    el("span", { class: "name", text: doc.name }),
    el("button", {
      class: "close", title: "Close", text: "×",
      onmousedown: (e) => e.stopPropagation(),
      onclick: (e) => { e.stopPropagation(); closeDoc(doc); },
    }));
    bar.appendChild(tab);
  }
  const has = S.docs.length > 0;
  $("editor-host").classList.toggle("hidden", !has);
  $("welcome").classList.toggle("hidden", has);
  if (!has) renderWelcome();
}

// empty the recent projects or recent files list
async function clearRecent(key) {
  try {
    S.prefs = await api("PUT", "/api/prefs", { [key]: [] });
  } catch (e) {
    errorMessage("Cannot save preferences: " + e.message);
    return;
  }
  if (!S.docs.length) renderWelcome();
}

function renderWelcome() {
  const box = $("welcome-recent");
  box.textContent = "";
  const recent = (S.prefs && S.prefs.recent_projects) || [];
  if (recent.length) {
    box.appendChild(el("p", { text: "Recent projects:" }));
    for (const p of recent.slice(0, 8)) {
      box.appendChild(el("a", { text: nativePath(p), onclick: () => openProject(p) }));
    }
    box.appendChild(el("a", { class: "clear", text: "Clear this list", onclick: () => clearRecent("recent_projects") }));
  }
}

function onDocChange() {
  const doc = S.active;
  if (!doc) return;
  const dirty = !view.state.doc.eq(doc.savedText);
  if (dirty !== doc.dirty) {
    doc.dirty = dirty;
    renderTabs();
    updateTitle();
  }
  scheduleSymbols();
}

// files being opened, so that two quick clicks open only one tab
const opening = new Map();

async function openFile(path, opts = {}) {
  path = cleanPath(path);
  if (/\.geany$/i.test(path) && !opts.asText) return openProject(path);
  const key = S.info && S.info.platform === "windows" ? path.toLowerCase() : path;
  if (opening.has(key)) {
    const doc = await opening.get(key);
    if (doc && opts.line) { activate(doc); CE.gotoLine(view, opts.line, opts.col); }
    return doc;
  }
  const pending = openFileNow(path, opts);
  opening.set(key, pending);
  try {
    return await pending;
  } finally {
    opening.delete(key);
  }
}

async function openFileNow(path, opts) {
  let doc = findDoc(path);
  if (!doc) {
    let f;
    try {
      f = await api("GET", "/api/file?path=" + q(path));
    } catch (e) {
      errorMessage("Cannot open " + nativePath(path) + ": " + e.message);
      return null;
    }
    if (!f.utf8) message(nativePath(path) + " is not valid UTF-8; it may not display correctly.", "warn");
    // reuse an empty untitled tab, as Geany does
    const blank = S.docs.length === 1 && !S.docs[0].path && !S.docs[0].dirty ? S.docs[0] : null;
    doc = addDoc({ path: f.path, text: f.content, mtime: f.mtime });
    if (blank) S.docs.splice(S.docs.indexOf(blank), 1);
    message("Opened " + nativePath(f.path));
    saveSessionSoon();
  }
  activate(doc);
  if (opts.line) CE.gotoLine(view, opts.line, opts.col);
  return doc;
}

function newFile() {
  const doc = addDoc({ path: null, text: "" });
  activate(doc);
}

async function saveDoc(doc, opts = {}) {
  if (!doc) return false;
  if (doc === S.active) doc.state = view.state;
  if (!doc.path || opts.saveAs) {
    const start = doc.path ? dirname(doc.path) : defaultDir();
    const path = await fileDialog({
      title: "Save As", mode: "save", dir: start,
      name: doc.path ? basename(doc.path) : doc.name,
    });
    if (!path) return false;
    if (!(doc.path && samePath(path, doc.path)) && findDoc(path)) {
      errorMessage(nativePath(path) + " is already open in another tab.");
      return false;
    }
    const existing = await api("GET", "/api/dir?path=" + q(dirname(path))).catch(() => null);
    if (existing && existing.entries.some((e) => samePath(e.name, basename(path)))) {
      if (!confirm(basename(path) + " already exists. Replace it?")) return false;
    }
    doc.path = path;
    doc.name = basename(path);
    doc.mtime = null;
    const lang = CE.languageFor(doc.name);
    if (lang !== doc.lang) {
      // the language changed (e.g. untitled -> .s), so start a new state
      doc.lang = lang;
      const head = doc.state.selection.main.head;
      const savedEqual = doc.state.doc.eq(doc.savedText);
      doc.state = newDocState(doc.state.doc.toString(), lang);
      if (savedEqual) doc.savedText = doc.state.doc;
      if (doc === S.active) {
        view.setState(doc.state);
        view.dispatch({ selection: { anchor: Math.min(head, view.state.doc.length) } });
        doc.state = view.state;
      }
    }
  }
  const text = doc.state.doc;
  try {
    const r = await api("PUT", "/api/file", {
      path: doc.path, content: text.toString(), mtime: opts.force ? undefined : doc.mtime,
    });
    doc.mtime = r.mtime;
    refreshFiles();
  } catch (e) {
    if (e.status === 409) {
      if (confirm(doc.name + " has been changed on disk by another program.\n\nSave anyway and overwrite those changes?")) {
        return saveDoc(doc, { force: true });
      }
      return false;
    }
    errorMessage("Cannot save " + nativePath(doc.path) + ": " + e.message);
    return false;
  }
  doc.savedText = text;
  doc.dirty = doc === S.active ? !view.state.doc.eq(text) : false;
  message("Saved " + nativePath(doc.path));
  renderTabs();
  updateChrome();
  saveSessionSoon();
  return true;
}

async function saveAll() {
  if (S.active) S.active.state = view.state;
  for (const doc of S.docs) {
    if (isDirty(doc)) {
      if (!(await saveDoc(doc))) return false;
    }
  }
  return true;
}

async function closeDoc(doc, opts = {}) {
  if (!doc) return true;
  if (isDirty(doc) && !opts.discard) {
    activate(doc);
    const answer = await choiceDialog("Save changes?",
      "The file '" + doc.name + "' is not saved.", ["Save", "Don't Save", "Cancel"]);
    if (answer === "Cancel" || answer === null) return false;
    if (answer === "Save" && !(await saveDoc(doc))) return false;
  }
  const i = S.docs.indexOf(doc);
  S.docs.splice(i, 1);
  if (S.active === doc) {
    S.active = null;
    const next = S.docs[Math.min(i, S.docs.length - 1)] || null;
    if (next) activate(next);
    else { renderTabs(); updateChrome(); refreshSymbols(); }
  } else {
    renderTabs();
  }
  saveSessionSoon();
  return true;
}

async function closeAll() {
  for (const doc of [...S.docs]) {
    if (!(await closeDoc(doc))) return false;
  }
  return true;
}

async function reloadDoc() {
  const doc = S.active;
  if (!doc || !doc.path) return;
  if (doc.dirty && !confirm("Discard your changes to " + doc.name + " and reload it from disk?")) return;
  const f = await api("GET", "/api/file?recent=0&path=" + q(doc.path)).catch((e) => {
    errorMessage("Cannot reload: " + e.message);
    return null;
  });
  if (!f) return;
  const pos = Math.min(view.state.selection.main.head, f.content.length);
  doc.state = newDocState(f.content, doc.lang);
  doc.savedText = doc.state.doc;
  doc.mtime = f.mtime;
  doc.dirty = false;
  view.setState(doc.state);
  view.dispatch({ selection: { anchor: pos }, scrollIntoView: true });
  renderTabs();
  updateChrome();
}

function defaultDir() {
  if (S.active && S.active.path) return dirname(S.active.path);
  if (S.project) return S.project.base_dir;
  return S.filesDir || S.info.start_dir;
}

// ---------------------------------------------------------------------
// chrome: title, status bar, menu state
// ---------------------------------------------------------------------

function updateTitle() {
  const parts = [];
  if (S.active) parts.push((S.active.dirty ? "*" : "") + S.active.name);
  if (S.project) parts.push(S.project.name);
  parts.push("Catalina IDE");
  document.title = parts.join(" - ");
}

function updateStatus() {
  if (S.active && view) {
    const c = CE.cursorInfo(view.state);
    $("st-pos").textContent = `line: ${c.line} / ${c.lines}   col: ${c.col}`;
    $("st-lang").textContent = "mode: " + (CE.languages[S.active.lang] || CE.languages.text).name;
    $("st-mode").textContent = S.active.dirty ? "MOD" : "";
  } else {
    $("st-pos").textContent = "";
    $("st-lang").textContent = "";
    $("st-mode").textContent = "";
  }
  $("st-project").textContent = S.project ? "Project: " + S.project.name : "No project";
}

function updateChrome() {
  updateTitle();
  updateStatus();
  updateToolbar();
  renderProject();
}

// ---------------------------------------------------------------------
// sidebar: project, files, symbols
// ---------------------------------------------------------------------

function showSide(pane) {
  for (const b of $("side-tabs").querySelectorAll("button")) {
    b.classList.toggle("active", b.dataset.pane === pane);
  }
  for (const p of ["project", "files", "symbols"]) {
    $("pane-" + p).classList.toggle("active", p === pane);
  }
  if (pane === "files") { if (S.filesDir) refreshFiles(); else showDir(defaultDir()); }
  if (pane === "symbols") refreshSymbols();
}

function projectMembers() {
  if (!S.project) return [];
  if (S.project.members && S.project.members.length) return S.project.members;
  return [];
}

function renderProject() {
  const head = $("project-head");
  const list = $("project-list");
  list.textContent = "";
  const actions = $("project-actions");
  actions.style.display = S.project ? "" : "none";
  if (!S.project) {
    head.textContent = "No project open";
    list.appendChild(el("li", { class: "empty", text: "Use Project → Open or Project → New." }));
    return;
  }
  head.textContent = S.project.name;
  head.title = nativePath(S.project.file);
  const members = projectMembers();
  if (!members.length) {
    list.appendChild(el("li", { class: "empty", text: "No files yet. Use + Current or + Files…" }));
  }
  for (const m of members) {
    const li = el("li", {
      class: "file" + (S.selectedMember && samePath(S.selectedMember, m) ? " selected" : ""),
      title: nativePath(m),
      text: relPath(m, S.project.base_dir),
      // one click selects the file and opens it (redrawing the list here
      // would swallow a double click)
      onclick: (e) => {
        S.selectedMember = m;
        for (const x of list.children) x.classList.toggle("selected", x === e.currentTarget);
        $("proj-remove").disabled = false;
        openFile(m);
      },
    });
    list.appendChild(li);
  }
  $("proj-add-current").disabled = !(S.active && S.active.path) ||
    members.some((m) => samePath(m, S.active.path));
  $("proj-remove").disabled = !S.selectedMember;
}

// list the Files tab's folder again (after a build, a save, or when the
// window gets the focus back), keeping the scroll position
async function refreshFiles() {
  if (!S.filesDir || !$("pane-files").classList.contains("active")) return;
  const list = $("files-list");
  const top = list.scrollTop;
  await showDir(S.filesDir, true);
  list.scrollTop = top;
}

async function showDir(path, quiet) {
  let d;
  try {
    d = await api("GET", "/api/dir?path=" + q(path || ""));
  } catch (e) {
    if (!quiet) errorMessage("Cannot list " + nativePath(path) + ": " + e.message);
    return;
  }
  S.filesDir = d.path;
  $("files-head").textContent = nativePath(d.path);
  fillFilesPlaces();
  const list = $("files-list");
  list.textContent = "";
  list.appendChild(el("li", { class: "dir", text: "..", ondblclick: () => showDir(d.parent) }));
  for (const e of d.entries) {
    if (e.name.startsWith(".")) continue;
    const full = join(d.path, e.name);
    const isProj = /\.geany$/i.test(e.name);
    list.appendChild(el("li", {
      class: e.dir ? "dir" : isProj ? "project" : "file",
      text: e.name, title: nativePath(full),
      ondblclick: () => (e.dir ? showDir(full) : openFile(full)),
    }));
  }
}

// the drive and folder list at the top of the Files tab
let filesPlaces = null;
async function fillFilesPlaces() {
  const sel = $("files-places");
  if (!filesPlaces) {
    filesPlaces = [];
    try { filesPlaces = (await api("GET", "/api/places")).places; } catch (e) { /* none */ }
    sel.addEventListener("change", () => { if (sel.value) showDir(sel.value); });
  }
  const list = filesPlaces.slice();
  if (S.project && S.project.base_dir) {
    list.unshift({ path: norm(S.project.base_dir), name: "Project", kind: "project" });
  }
  sel.textContent = "";
  sel.appendChild(el("option", { value: "", text: "Go to…" }));
  for (const p of list) sel.appendChild(el("option", { value: p.path, text: p.name + "  " + nativePath(p.path) }));
  sel.value = "";
}

let symbolTimer = null;
function scheduleSymbols() {
  clearTimeout(symbolTimer);
  symbolTimer = setTimeout(refreshSymbols, 600);
}

function refreshSymbols() {
  if (!$("pane-symbols").classList.contains("active")) return;
  const list = $("symbols-list");
  list.textContent = "";
  if (!S.active) return;
  const syms = CE.symbols(view.state, S.active.lang);
  if (!syms.length) {
    list.appendChild(el("li", { class: "empty", text: "No symbols found" }));
    return;
  }
  // grouped by kind, as in Geany's symbol list
  const GROUPS = [["function", "Functions"], ["macro", "Macros"], ["struct", "Structs"],
    ["union", "Unions"], ["enum", "Enums"], ["typedef", "Typedefs"], ["variable", "Variables"],
    ["extern", "Extern Variables"], ["label", "Labels"]];
  const known = new Set(GROUPS.map((g) => g[0]));
  for (const s of syms) if (!known.has(s.kind)) { known.add(s.kind); GROUPS.push([s.kind, s.kind]); }
  for (const [kind, heading] of GROUPS) {
    const these = syms.filter((s) => s.kind === kind).sort((a, b) => a.name.localeCompare(b.name));
    if (!these.length) continue;
    list.appendChild(el("li", { class: "group", text: heading }));
    for (const s of these) {
      list.appendChild(el("li", {
        class: "sym", title: s.kind + " " + s.name + ", line " + s.line,
        onclick: () => CE.gotoLine(view, s.line),
      }, s.name));
    }
  }
}

// ---------------------------------------------------------------------
// projects
// ---------------------------------------------------------------------

async function openProject(path) {
  if (S.project && samePath(S.project.file, path)) return;
  if (S.project && !(await closeProject())) return;
  let p;
  try {
    p = await api("GET", "/api/project?path=" + q(path));
  } catch (e) {
    errorMessage("Cannot open project " + nativePath(path) + ": " + e.message);
    return;
  }
  // Geany projects have no file list, only the files left open; start
  // the IDE's list from those
  if (!p.members.length && p.files.length) p.members = p.files.map((f) => f.path);
  S.project = p;
  S.selectedMember = null;
  message("Opened project " + p.name + " (" + nativePath(p.file) + ")");
  await loadMenu();
  // reopen the project's session
  const pageDoc = [];
  for (const f of p.files) {
    const doc = await openFile(f.path).catch(() => null);
    if (doc) pageDoc.push(doc);
  }
  const current = pageDoc[p.current_page] || pageDoc[0];
  if (current) activate(current);
  S.filesDir = null;
  if ($("pane-files").classList.contains("active")) showDir(p.base_dir);
  showSide("project");
  S.prefs = await api("GET", "/api/prefs").catch(() => S.prefs);
  updateChrome();
  buildMenus();
}

async function saveProject(changes) {
  if (!S.project) return null;
  const body = Object.assign({
    file: S.project.file,
    members: S.project.members,
  }, sessionInfo(), changes || {});
  try {
    const p = await api("PUT", "/api/project", body);
    if (!p.members.length && S.project.members.length && !(changes && changes.members)) {
      p.members = S.project.members;
    }
    S.project = p;
    return p;
  } catch (e) {
    errorMessage("Cannot save project: " + e.message);
    return null;
  }
}

function sessionInfo() {
  const files = S.docs.filter((d) => d.path).map((d) => ({
    path: d.path,
    pos: (d === S.active ? view.state : d.state).selection.main.head,
  }));
  const withPath = S.docs.filter((d) => d.path);
  const page = Math.max(0, withPath.indexOf(S.active));
  return { files, current_page: page };
}

let sessionTimer = null;
function saveSessionSoon() {
  clearTimeout(sessionTimer);
  sessionTimer = setTimeout(saveSession, 1500);
}

async function saveSession() {
  clearTimeout(sessionTimer);
  if (S.project) {
    await saveProject();
  } else if (S.prefs) {
    const files = S.docs.filter((d) => d.path).map((d) => d.path);
    await api("PUT", "/api/prefs", { session: files }).catch(() => null);
  }
}

async function closeProject() {
  if (!S.project) return true;
  await saveSession();
  if (!(await closeAll())) return false;
  message("Closed project " + S.project.name);
  S.project = null;
  S.selectedMember = null;
  await loadMenu();
  updateChrome();
  buildMenus();
  return true;
}

async function newProject() {
  const values = await formDialog("New Project", [
    { name: "name", label: "Name:", value: "" },
    { name: "dir", label: "Folder:", value: defaultDir(), browse: true,
      hint: "The project file is saved in this folder as name.geany" },
    { name: "options", label: "Catalina options:", type: "textarea", value: "",
      hint: "e.g. -p2 -lc -C NO_REBOOT" },
  ], "Create");
  if (!values || !values.name.trim()) return;
  const name = values.name.trim();
  const path = join(values.dir.trim() || defaultDir(), name + ".geany");
  if (S.project && !(await closeProject())) return;
  try {
    await api("POST", "/api/project", { path, name, options: values.options });
  } catch (e) {
    errorMessage("Cannot create project: " + e.message);
    return;
  }
  await openProject(path);
}

async function openProjectDialog() {
  const path = await fileDialog({ title: "Open Project", mode: "open", dir: defaultDir(), filter: /\.geany$/i });
  if (path) await openProject(path);
}

async function addFilesToProject(paths) {
  if (!S.project) return;
  const members = [...S.project.members];
  let added = 0;
  for (const p of paths) {
    if (!members.some((m) => samePath(m, p))) { members.push(norm(p)); added++; }
  }
  if (!added) return;
  S.project.members = members;
  if (await saveProject({ members })) {
    message("Added " + added + " file" + (added > 1 ? "s" : "") + " to project " + S.project.name);
  }
  renderProject();
}

async function removeFromProject() {
  if (!S.project || !S.selectedMember) return;
  const members = S.project.members.filter((m) => !samePath(m, S.selectedMember));
  S.project.members = members;
  S.selectedMember = null;
  await saveProject({ members });
  renderProject();
}

async function addFilesDialog() {
  const paths = await fileDialog({ title: "Add Files to Project", mode: "multi", dir: defaultDir() });
  if (paths && paths.length) {
    await addFilesToProject(paths);
    for (const p of paths) await openFile(p);
  }
}

// Project → Properties, after Geany's project dialog (with Catalina's
// options, baud rate and loader) plus its Build page
async function projectProperties() {
  if (!S.project) return;
  const p = S.project;
  let menuInfo;
  try {
    menuInfo = await api("GET", "/api/build/menu?project=" + q(p.file));
  } catch (e) {
    errorMessage(e.message);
    return;
  }
  const defaults = new Map(menuInfo.defaults.map((i) => [i.id, i]));
  const current = new Map(menuInfo.items.map((i) => [i.id, i]));

  const f = {
    name: el("input", { type: "text", value: p.name, size: 40 }),
    description: el("textarea", { rows: 3, cols: 50 }),
    base_path: el("input", { type: "text", value: p.base_path, size: 40 }),
    file_patterns: el("input", { type: "text", value: p.file_patterns }),
    options: el("textarea", { rows: 6, cols: 60 }),
    baudrate: el("input", { type: "text", value: p.baudrate, size: 12 }),
    loader: el("input", { type: "text", value: p.loader, size: 20 }),
  };
  f.description.value = p.description;
  f.options.value = p.options;

  const projectPage = el("div", { class: "tabpage" },
    el("div", { class: "form" },
      el("label", { text: "Filename:" }), el("span", { text: nativePath(p.file) }),
      el("label", { text: "Name:" }), f.name,
      el("label", { class: "top", text: "Description:" }), f.description,
      el("label", { text: "Base path:" }), f.base_path,
      el("div", { class: "hint", text: "Relative to the project file. Used for %p in build commands." }),
      el("label", { text: "File patterns:" }), f.file_patterns));

  const catalinaPage = el("div", { class: "tabpage active" },
    el("div", { class: "form" },
      el("label", { class: "top", text: "Catalina options:" }), f.options,
      el("div", { class: "hint", text:
        "A space-separated list of Catalina symbols (e.g. -C SYMBOL) or C symbols (e.g. -D SYMBOL) " +
        "to define, the libraries to use (e.g. -lc, -lthreads) and any other options (e.g. -g3 or -O5). " +
        "Multiple lines are permitted. Used for %o." }),
      el("label", { text: "Baudrate:" }), f.baudrate,
      el("div", { class: "hint", text: "The baud rate for payload when downloading or interacting (default 115200). Used for %b." }),
      el("label", { text: "Loader:" }), f.loader,
      el("div", { class: "hint", text: "Extra payload options, e.g. a special loader (SRAM, FLASH, XMM, EEPROM). Leave blank for a normal Hub RAM load. Used for %x." })));

  // build commands table
  const rows = [];
  const table = el("table", { class: "build" },
    el("tr", null, el("th", { text: "" }), el("th", { text: "Label" }), el("th", { text: "Command" }),
      el("th", { text: "Working dir" }), el("th", { text: "Terminal", title: "Run in a separate terminal window (for interactive programs)" })));
  const groups = [["FT", "C commands", 6], ["NF", "Independent commands", 4], ["EX", "Execute commands", 6]];
  for (const [g, title, n] of groups) {
    table.appendChild(el("tr", null, el("td", { class: "group", colspan: 5, text: title })));
    for (let i = 0; i < n; i++) {
      const id = g + "_" + String(i).padStart(2, "0");
      const cur = current.get(id) || { label: "", command: "", dir: "", terminal: false };
      const def = defaults.get(id) || { label: "", command: "", dir: "", terminal: false };
      const row = {
        id, def,
        lbl: el("input", { type: "text", class: "lbl", value: cur.label }),
        cmd: el("input", { type: "text", class: "cmd", value: cur.command }),
        wd: el("input", { type: "text", class: "wd", value: cur.dir }),
        tm: el("input", { type: "checkbox", checked: cur.terminal }),
      };
      const mark = () => {
        row.lbl.classList.toggle("changed", row.lbl.value !== def.label);
        row.cmd.classList.toggle("changed", row.cmd.value !== def.command);
        row.wd.classList.toggle("changed", row.wd.value !== def.dir);
      };
      for (const inp of [row.lbl, row.cmd, row.wd]) inp.addEventListener("input", mark);
      mark();
      const reset = el("button", { class: "small", text: "↺", title: "Reset to the default",
        onclick: () => {
          row.lbl.value = def.label; row.cmd.value = def.command; row.wd.value = def.dir;
          row.tm.checked = def.terminal; mark();
        } });
      rows.push(row);
      table.appendChild(el("tr", null, el("td", null, reset), el("td", null, row.lbl),
        el("td", null, row.cmd), el("td", null, row.wd), el("td", { style: "text-align:center" }, row.tm)));
    }
  }
  const buildPage = el("div", { class: "tabpage" },
    el("div", { class: "hint", style: "margin:0", text:
      "%f file name, %e file name without extension, %d file's folder, %p project folder, " +
      "%o Catalina options, %b baud rate, %x loader, %n project name, %l line. " +
      "Changed commands (highlighted) are saved in the project file." }),
    table);

  const pages = { Project: projectPage, Catalina: catalinaPage, Build: buildPage };
  const tabbar = el("div", { class: "tabbar" });
  for (const name of Object.keys(pages)) {
    tabbar.appendChild(el("button", {
      class: name === "Catalina" ? "active" : null, text: name,
      onclick: (e) => {
        for (const b of tabbar.children) b.classList.toggle("active", b === e.target);
        for (const [n, pg] of Object.entries(pages)) pg.classList.toggle("active", n === name);
      },
    }));
  }
  const ok = await modal("Project Properties", [tabbar, projectPage, catalinaPage, buildPage],
    ["Cancel", "OK"], "OK");
  if (ok !== "OK") return;

  const build_menu = Object.assign({}, p.build_menu);
  // drop keys the table manages, then add back those that differ from the defaults
  for (const k of Object.keys(build_menu)) {
    if (/^C?(FT|NF|EX)_\d\d_(LB|CM|WD|TM)$/.test(k)) delete build_menu[k];
  }
  for (const r of rows) {
    if (r.lbl.value !== r.def.label) build_menu[r.id + "_LB"] = r.lbl.value;
    if (r.cmd.value !== r.def.command) build_menu[r.id + "_CM"] = r.cmd.value;
    if (r.wd.value !== r.def.dir) build_menu[r.id + "_WD"] = r.wd.value;
    if (r.tm.checked !== r.def.terminal) build_menu[r.id + "_TM"] = r.tm.checked ? "true" : "false";
  }
  const saved = await saveProject({
    name: f.name.value, description: f.description.value, base_path: f.base_path.value,
    file_patterns: f.file_patterns.value, options: f.options.value,
    baudrate: f.baudrate.value.trim(), loader: f.loader.value.trim(), build_menu,
  });
  if (saved) {
    message("Saved project properties");
    await loadMenu();
    buildMenus();
    updateChrome();
  }
}

// ---------------------------------------------------------------------
// build commands
// ---------------------------------------------------------------------

const BUILD_KEYS = { FT_00: "F8", FT_01: "F9", NF_00: "Shift+F9", EX_00: "F5" };

async function loadMenu() {
  try {
    const qs = S.project ? "?project=" + q(S.project.file) : "";
    const m = await api("GET", "/api/build/menu" + qs);
    S.menu = m.items;
  } catch (e) {
    errorMessage("Cannot load the build menu: " + e.message);
    S.menu = [];
  }
  buildToolbar();
}

function menuItem(id) {
  return S.menu.find((i) => i.id === id);
}

function needsFile(item) {
  return /%[fed]/.test(item.command);
}

// the open file that file commands (Compile File, Build File ...) apply
// to: the current tab, if it is a C or PASM source file
function activeSourceFile() {
  const d = S.active;
  if (!d) return null;
  if (!d.path) return d.dirty ? d : null;          // unsaved: Save As first
  return ["c", "pasm"].includes(CE.languageFor(d.name)) ? d : null;
}

// The Catalina IDE only does C projects, so when no C file is open (or
// the current tab is not one), file commands use the project's main C
// file: <project>.c if there is one, else the first .c file (or failing
// that, the first .h file) in the project, then in the project folder.
async function assumedCFile() {
  if (!S.project) return null;
  const want = (S.project.name || "").toLowerCase() + ".c";
  const pick = (paths) =>
    paths.find((p) => basename(p).toLowerCase() === want) ||
    paths.find((p) => /\.c$/i.test(p)) || paths.find((p) => /\.h$/i.test(p)) || null;
  let found = pick(projectMembers());
  if (!found) {
    try {
      const d = await api("GET", "/api/dir?path=" + q(S.project.base_dir));
      found = pick(d.entries.filter((e) => !e.dir).map((e) => join(d.path, e.name)));
    } catch (e) { /* no folder listing */ }
  }
  return found;
}

async function runBuild(id) {
  const item = menuItem(id);
  if (!item || !item.command) return;
  if (S.job) {
    errorMessage("A command is already running. Stop it first.");
    return;
  }
  let file = S.active && S.active.path ? S.active.path : undefined;
  let assumed = null;
  if (needsFile(item)) {
    const src = activeSourceFile();
    if (src) {
      file = src.path;
    } else {
      file = await assumedCFile();
      if (!file) {
        errorMessage("'" + item.label.replace(/_/g, "") + "' needs a C file. Open one, or add one to the project.");
        return;
      }
      assumed = (S.active ? "The current file is not a C file" : "No project files currently open") +
        " - C project assumed, using " + basename(file) + ".";
    }
  }
  if (!(await saveAll())) return;
  if (!file && S.active && S.active.path) file = S.active.path;   // after Save As
  let extra;
  if (id === "NF_01") {
    extra = await promptDialog("Make Custom Target", "Enter custom options or targets for make:", "");
    if (extra === null) return;
  }
  const body = {
    id, project: S.project ? S.project.file : undefined,
    file,
    line: S.active && !assumed ? CE.cursorInfo(view.state).line : undefined,
    extra,
  };
  let job;
  try {
    job = await api("POST", "/api/build/run", body);
  } catch (e) {
    errorMessage(e.message);
    return;
  }
  followJob(job);
  if (assumed) compiler.addRaw(assumed, "info");
}

function followJob(job) {
  compiler.clear();
  compiler.dir = norm(job.dir || defaultDir());
  showBottom("compiler");
  compiler.addRaw(job.command + (job.dir ? "  (in directory: " + nativePath(job.dir) + ")" : ""), "cmd");
  if (job.terminal) compiler.addRaw("Running in a separate terminal window.", "info");
  S.lastMarkers = new Map();
  applyMarkers();
  const es = new EventSource("/api/jobs/" + job.id + "/events?token=" + q(TOKEN));
  S.job = { id: job.id, source: es, label: job.label };
  updateToolbar();
  $("st-job").textContent = job.label + "…";
  $("st-job").classList.add("running");
  es.addEventListener("output", (e) => compiler.addText(JSON.parse(e.data).text));
  es.addEventListener("exit", (e) => {
    const d = JSON.parse(e.data);
    compiler.finish();
    const secs = (d.elapsed_ms / 1000).toFixed(1);
    if (job.terminal) {
      compiler.addRaw("Terminal started.", "info");
    } else if (d.code === 0) {
      compiler.addRaw("Finished successfully (" + secs + " s).", "ok");
    } else {
      compiler.addRaw("Failed (exit code " + d.code + ", " + secs + " s).", "fail");
    }
    endJob(d.code === 0 ? job.label + " done" : job.label + " failed");
  });
  es.onerror = () => {
    if (S.job && S.job.id === job.id) {
      compiler.finish();
      endJob("");
    }
  };
}

function endJob(status) {
  if (S.job) S.job.source.close();
  S.job = null;
  $("st-job").textContent = status;
  $("st-job").classList.remove("running");
  updateToolbar();
  refreshFiles();
}

async function stopJob() {
  if (!S.job) return;
  await api("POST", "/api/jobs/" + S.job.id + "/kill").catch(() => null);
  compiler.addRaw("Stopped.", "fail");
}

// ---------------------------------------------------------------------
// menus and toolbar
// ---------------------------------------------------------------------

function closeMenus() {
  for (const m of document.querySelectorAll(".menu.open")) m.classList.remove("open");
  $("menu-backdrop").classList.remove("show");
}

function renderMenuItems(items) {
  const box = el("div", { class: "menu-items" });
  for (const it of items) {
    if (it === "-") { box.appendChild(el("div", { class: "menu-sep" })); continue; }
    if (!it) continue;
    const disabled = it.enabled === false;
    const item = el("div", { class: "menu-item" + (disabled ? " disabled" : "") + (it.items ? " sub" : "") },
      it.checked ? el("span", { class: "check", text: it.radio ? "•" : "✓" }) : null,
      el("span", { text: it.label }), it.key ? el("span", { class: "key", text: it.key }) : null);
    if (it.items) {
      item.appendChild(renderMenuItems(it.items.length ? it.items : [{ label: "(none)", enabled: false }]));
    } else if (!disabled) {
      item.addEventListener("click", (e) => {
        e.stopPropagation();
        closeMenus();
        Promise.resolve(it.action()).catch((err) => errorMessage(err.message));
      });
    }
    box.appendChild(item);
  }
  return box;
}

function menuDefs() {
  const cfg = S.settings;
  const hasDoc = !!S.active;
  const hasProj = !!S.project;
  const recentProjects = ((S.prefs && S.prefs.recent_projects) || []).map((p) => ({
    label: nativePath(p), action: () => openProject(p),
  }));
  const recentFiles = ((S.prefs && S.prefs.recent_files) || []).slice(0, 12).map((p) => ({
    label: nativePath(p), action: () => openFile(p),
  }));
  recentProjects.push("-", { label: "Clear Recent Projects", enabled: recentProjects.length > 0,
                             action: () => clearRecent("recent_projects") });
  recentFiles.push("-", { label: "Clear Recent Files", enabled: recentFiles.length > 0,
                          action: () => clearRecent("recent_files") });
  const buildItems = [];
  let lastGroup = null;
  for (const it of S.menu) {
    if (lastGroup && it.group !== lastGroup) buildItems.push("-");
    lastGroup = it.group;
    buildItems.push({
      label: it.label.replace(/_/g, ""),
      key: BUILD_KEYS[it.id],
      enabled: !!it.command && !S.job && (!needsFile(it) || hasDoc || hasProj),
      action: () => runBuild(it.id),
    });
  }
  buildItems.push("-", { label: "Set Build Commands…", enabled: hasProj, action: projectProperties });
  if (S.job) buildItems.push({ label: "Stop", action: stopJob });
  return [
    { label: "File", items: [
      { label: "New", key: "Ctrl+N", action: newFile },
      { label: "Open…", key: "Ctrl+O", action: openFileDialog },
      { label: "Recent Files", items: recentFiles },
      "-",
      { label: "Save", key: "Ctrl+S", enabled: hasDoc, action: () => saveDoc(S.active) },
      { label: "Save As…", enabled: hasDoc, action: () => saveDoc(S.active, { saveAs: true }) },
      { label: "Save All", key: "Ctrl+Shift+S", enabled: hasDoc, action: saveAll },
      { label: "Reload", enabled: hasDoc && !!(S.active && S.active.path), action: reloadDoc },
      "-",
      { label: "Close", key: "Ctrl+W", enabled: hasDoc, action: () => closeDoc(S.active) },
      { label: "Close All", key: "Ctrl+Shift+W", enabled: hasDoc, action: closeAll },
      "-",
      { label: "Quit (stop the IDE server)", action: quit },
    ] },
    { label: "Edit", items: [
      { label: "Undo", key: "Ctrl+Z", enabled: hasDoc, action: () => CE.undo(view) },
      { label: "Redo", key: "Ctrl+Y", enabled: hasDoc, action: () => CE.redo(view) },
      "-",
      { label: "Select All", key: "Ctrl+A", enabled: hasDoc, action: () => {
        view.dispatch({ selection: { anchor: 0, head: view.state.doc.length } }); view.focus();
      } },
      "-",
      { label: "Preferences…", key: "Ctrl+Alt+P", action: () => preferences() },
    ] },
    { label: "Search", items: [
      { label: "Find / Replace…", key: "Ctrl+F", enabled: hasDoc, action: () => { CE.openSearch(view); } },
      { label: "Go to Line…", key: "Ctrl+L", enabled: hasDoc, action: goToLine },
      "-",
      { label: "Next Error", key: "F4", action: () => jumpError(1) },
      { label: "Previous Error", key: "Shift+F4", action: () => jumpError(-1) },
    ] },
    { label: "View", items: [
      { label: "Color Scheme", items: [
        { label: "Light", radio: true, checked: cfg.theme !== "dark", action: () => setSettings({ theme: "light" }) },
        { label: "Dark", radio: true, checked: cfg.theme === "dark", action: () => setSettings({ theme: "dark" }) },
      ] },
      { label: "Editor Font…", action: () => preferences("font") },
      { label: "Toolbar", items: [
        { label: "Icons and Text", radio: true, checked: S.ui.toolbar !== "icons", action: () => setUi({ toolbar: "both" }) },
        { label: "Icons Only", radio: true, checked: S.ui.toolbar === "icons", action: () => setUi({ toolbar: "icons" }) },
        "-",
        { label: "Customize Toolbar…", action: customizeToolbar },
      ] },
      "-",
      { label: "Show Line Numbers", checked: cfg.lineNumbers, action: () => setSettings({ lineNumbers: !cfg.lineNumbers }) },
      { label: "Show Fold Margin", checked: cfg.foldMargin, action: () => setSettings({ foldMargin: !cfg.foldMargin }) },
      { label: "Show White Space", checked: cfg.whitespace, action: () => setSettings({ whitespace: !cfg.whitespace }) },
      { label: "Highlight Current Line", checked: cfg.activeLine, action: () => setSettings({ activeLine: !cfg.activeLine }) },
      { label: "Show Long Line Marker", checked: !!cfg.longLine,
        action: () => setSettings({ longLine: cfg.longLine ? 0 : (S.lastLongLine || 72) }) },
      "-",
      { label: "Show/Hide Sidebar", key: "F6", action: toggleSidebar },
      { label: "Show/Hide Message Window", key: "F7", action: () => toggleBottom() },
      "-",
      { label: "Zoom In", key: "Ctrl++", action: () => zoom(1) },
      { label: "Zoom Out", key: "Ctrl+-", action: () => zoom(-1) },
      { label: "Normal Size", key: "Ctrl+0", action: () => zoom(0) },
    ] },
    { label: "Document", items: [
      { label: "Line Wrapping", checked: cfg.wrap, action: () => setSettings({ wrap: !cfg.wrap }) },
      { label: "Auto-close Brackets and Quotes", checked: cfg.closeBrackets,
        action: () => setSettings({ closeBrackets: !cfg.closeBrackets }) },
      "-",
      { label: "Indent Type", items: [
        { label: "Spaces", radio: true, checked: !cfg.useTabs, action: () => setSettings({ useTabs: false }) },
        { label: "Tabs", radio: true, checked: cfg.useTabs, action: () => setSettings({ useTabs: true }) },
      ] },
      { label: "Indent Width", items: [2, 3, 4, 8].map((n) => ({
        label: String(n), radio: true, checked: cfg.indentWidth === n, action: () => setSettings({ indentWidth: n }),
      })) },
      { label: "Tab Width", items: [2, 4, 8].map((n) => ({
        label: String(n), radio: true, checked: cfg.tabSize === n, action: () => setSettings({ tabSize: n }),
      })) },
      { label: "File Statistics…", enabled: hasDoc, action: fileStatistics },
      "-",
      { label: "Long Line Marker Column…", action: async () => {
        const v = await promptDialog("Long Line Marker", "Column (0 for none):", String(cfg.longLine || 0));
        if (v !== null && +v >= 0) { if (+v) S.lastLongLine = +v; setSettings({ longLine: Math.floor(+v) }); }
      } },
    ] },
    { label: "Project", items: [
      { label: "New…", action: newProject },
      { label: "Open…", action: openProjectDialog },
      { label: "Recent Projects", items: recentProjects },
      { label: "Close", enabled: hasProj, action: closeProject },
      "-",
      { label: "Add Current File", enabled: hasProj && hasDoc && !!(S.active && S.active.path),
        action: () => addFilesToProject([S.active.path]) },
      { label: "Add Files…", enabled: hasProj, action: addFilesDialog },
      "-",
      { label: "Project Statistics…", enabled: hasProj, action: projectStatistics },
      "-",
      { label: "Properties", enabled: hasProj, action: projectProperties },
    ] },
    { label: "Build", items: buildItems },
    { label: "Help", items: [
      { label: "Keyboard Shortcuts…", key: "Ctrl+F1", action: keyboardShortcuts },
      { label: "Getting Started with the Catalina IDE", action: () => openDocument("Getting Started with the Catalina IDE.pdf") },
      "-",
      { label: "About Catalina IDE", action: about },
    ] },
  ];
}

function buildMenus() {
  const bar = $("menubar");
  bar.textContent = "";
  for (const def of menuDefs()) {
    const menu = el("div", { class: "menu" }, el("div", { class: "menu-title", text: def.label }));
    menu.appendChild(renderMenuItems(def.items));
    const title = menu.firstChild;
    title.addEventListener("mousedown", (e) => {
      e.preventDefault();
      const open = menu.classList.contains("open");
      closeMenus();
      if (!open) {
        rebuildMenu(menu, def.label);
        menu.classList.add("open");
        $("menu-backdrop").classList.add("show");
      }
    });
    title.addEventListener("mouseenter", () => {
      if (document.querySelector(".menu.open") && !menu.classList.contains("open")) {
        closeMenus();
        rebuildMenu(menu, def.label);
        menu.classList.add("open");
        $("menu-backdrop").classList.add("show");
      }
    });
    bar.appendChild(menu);
  }
}

// menus are rebuilt on opening so that enabled states are current
function rebuildMenu(menu, label) {
  const def = menuDefs().find((d) => d.label === label);
  menu.replaceChild(renderMenuItems(def.items), menu.lastChild);
}


// toolbar icons (24 x 24, drawn with strokes; "fill" parts are solid)
const ICONS = {
  new: '<path d="M6 2.5h8.5l4.5 4.5v14.5H6z"/><path d="M14.5 2.5V7H19"/><path d="M12.5 11v6M9.5 14h6"/>',
  open: '<path d="M3 6.5h6l2 2h9.5v11H3z"/><path d="M3 10.5h17.5"/>',
  save: '<path d="M4 3.5h12.5l3.5 3.5v13.5H4z"/><path d="M8 3.5v5h7.5v-5"/><path d="M7.5 20.5v-6.5h9v6.5"/>',
  saveall: '<path d="M7 6.5h10.5l3 3v11.5H7z"/><path d="M10 6.5v4h6v-4"/><path d="M4 17.5V3.5h11"/>',
  close: '<path d="M6 2.5h8.5l4.5 4.5v14.5H6z"/><path d="M10 12l5 5M15 12l-5 5"/>',
  compile: '<path d="M8.5 5.5L3 12l5.5 6.5"/><path d="M15.5 5.5L21 12l-5.5 6.5"/><path d="M13.5 4l-3 16"/>',
  build: '<path d="M13.5 3.5l7 7-3 3-7-7z"/><path d="M11.5 8.5L3.5 16.5l4 4 8-8"/>',
  make: '<path d="M12 3l9 4.5-9 4.5-9-4.5z"/><path d="M3 12l9 4.5 9-4.5"/><path d="M3 16.5L12 21l9-4.5"/>',
  download: '<path class="fill run" d="M7 4.5l13 7.5-13 7.5z"/>',
  interact: '<path d="M2.5 4.5h19v15h-19z"/><path d="M6.5 9.5l3.5 2.5-3.5 2.5"/><path d="M12.5 15h5"/>',
  stop: '<path class="fill stop" d="M6 6h12v12H6z"/>',
  props: '<path d="M4 6.5h9M17 6.5h3M4 12h3M11 12h9M4 17.5h11M19 17.5h1"/><circle cx="15" cy="6.5" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="17" cy="17.5" r="2"/>',
};

function icon(name) {
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("viewBox", "0 0 24 24");
  svg.setAttribute("aria-hidden", "true");
  // the markup is our own constant, not user data
  svg.innerHTML = ICONS[name] || "";
  return svg;
}

// Toolbar items after the fixed file buttons (New ... Close). They can be
// changed with View -> Customize Toolbar and are kept in prefs.ui.toolbarItems.
//   { type: "build", id: "FT_00", label, icon }   a Build menu command
//   { type: "action", action: "stop", label, icon } another command
//   { type: "search" }, { type: "goto" }, { type: "sep" }
const DEFAULT_TOOLBAR = [
  { type: "sep" },
  { type: "build", id: "FT_00", label: "Compile", icon: "compile" },
  { type: "build", id: "FT_01", label: "Build", icon: "build" },
  { type: "build", id: "NF_00", label: "Make", icon: "make" },
  { type: "build", id: "EX_00", label: "Download", icon: "download" },
  { type: "build", id: "EX_01", label: "Interact", icon: "interact" },
  { type: "action", action: "stop", label: "Stop", icon: "stop" },
  { type: "sep" },
  { type: "action", action: "props", label: "Properties", icon: "props" },
  { type: "sep" },
  { type: "search" },
  { type: "goto" },
];

// commands other than build commands that can go on the toolbar
const TOOL_ACTIONS = {
  stop: { label: "Stop", icon: "stop", title: "Stop the running command", run: () => stopJob(),
          enabled: () => !!S.job },
  props: { label: "Properties", icon: "props", title: "Project properties", run: () => projectProperties(),
           enabled: () => !!S.project },
  prefs: { label: "Preferences", icon: "gear", title: "Preferences", run: () => preferences() },
  find: { label: "Find", icon: "search", title: "Find and replace (Ctrl+F)", run: () => CE.openSearch(view),
          enabled: () => !!S.active },
  reload: { label: "Reload", icon: "reload", title: "Reload the current file from disk", run: () => reloadDoc(),
            enabled: () => !!(S.active && S.active.path) },
  newproj: { label: "New Project", icon: "newproj", title: "Create a new project", run: () => newProject() },
  openproj: { label: "Open Project", icon: "openproj", title: "Open a project", run: () => openProjectDialog() },
  addfiles: { label: "Add Files", icon: "plus", title: "Add files to the project", run: () => addFilesDialog(),
              enabled: () => !!S.project },
  sidebar: { label: "Sidebar", icon: "sidebar", title: "Show or hide the sidebar (F6)", run: () => toggleSidebar() },
  messages: { label: "Messages", icon: "panel", title: "Show or hide the message window (F7)", run: () => toggleBottom() },
  theme: { label: "Theme", icon: "moon", title: "Switch between the light and dark colour schemes",
           run: () => setSettings({ theme: S.settings.theme === "dark" ? "light" : "dark" }) },
  zoomin: { label: "Zoom In", icon: "zoomin", title: "Larger text (Ctrl++)", run: () => zoom(1) },
  zoomout: { label: "Zoom Out", icon: "zoomout", title: "Smaller text (Ctrl+-)", run: () => zoom(-1) },
  quit: { label: "Quit", icon: "power", title: "Stop the IDE server", run: () => quit() },
};

Object.assign(ICONS, {
  gear: '<circle cx="12" cy="12" r="3"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1"/>',
  search: '<circle cx="10.5" cy="10.5" r="6"/><path d="M15 15l5.5 5.5"/>',
  reload: '<path d="M19.5 12a7.5 7.5 0 1 1-2.2-5.3"/><path d="M19.5 4v4h-4"/>',
  newproj: '<path d="M3 6.5h6l2 2h9.5v11H3z"/><path d="M12 11.5v5M9.5 14h5"/>',
  openproj: '<path d="M3 6.5h6l2 2h9.5v11H3z"/><circle cx="12" cy="14" r="2.2"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  sidebar: '<path d="M3 4.5h18v15H3z"/><path d="M9 4.5v15"/>',
  panel: '<path d="M3 4.5h18v15H3z"/><path d="M3 14h18"/>',
  moon: '<path d="M20 14.5A8 8 0 0 1 9.5 4a8 8 0 1 0 10.5 10.5z"/>',
  zoomin: '<circle cx="10.5" cy="10.5" r="6"/><path d="M15 15l5.5 5.5M10.5 8v5M8 10.5h5"/>',
  zoomout: '<circle cx="10.5" cy="10.5" r="6"/><path d="M15 15l5.5 5.5M8 10.5h5"/>',
  power: '<path d="M12 3v8"/><path d="M7 6a7.5 7.5 0 1 0 10 0"/>',
  bug: '<path d="M8 9h8v6a4 4 0 0 1-8 0z"/><path d="M9.5 6.5L8 4.5M14.5 6.5L16 4.5M12 9v10M4 13h4M16 13h4M5 8.5l3 1.5M19 8.5l-3 1.5M5 18l3-2M19 18l-3-2"/>',
  broom: '<path d="M14 3l-4 9"/><path d="M6 12h8l2 9H4z"/>',
  play: '<path d="M7 4.5l13 7.5-13 7.5z"/>',
  tool: '<path d="M14.5 6.5a4 4 0 0 0 5 5L12 19l-3 1 1-3 7.5-7.5"/><path d="M4 20l5-5"/>',
});

function toolbarItems() {
  const items = S.ui.toolbarItems;
  return Array.isArray(items) && items.length ? items : DEFAULT_TOOLBAR;
}

let toolbarEntries = [];   // [{ item, el }] for updateToolbar

function buildToolbar() {
  const bar = $("toolbar");
  bar.textContent = "";
  toolbarEntries = [];
  const add = (key, iconName, label, title, action) => {
    const b = el("button", {
      title, "aria-label": label,
      onclick: () => Promise.resolve(action()).catch((e) => errorMessage(e.message)),
    }, icon(iconName), el("span", { class: "label", text: label }));
    bar.appendChild(b);
    return b;
  };
  const fixed = (key, iconName, label, title, action) => {
    toolbarEntries.push({ item: { type: "fixed", key }, el: add(key, iconName, label, title, action) });
  };
  fixed("new", "new", "New", "New file (Ctrl+N)", newFile);
  fixed("open", "open", "Open", "Open a file (Ctrl+O)", openFileDialog);
  fixed("save", "save", "Save", "Save the current file (Ctrl+S)", () => saveDoc(S.active));
  fixed("saveall", "saveall", "Save All", "Save all files (Ctrl+Shift+S)", saveAll);
  fixed("close", "close", "Close", "Close the current file (Ctrl+W)", () => closeDoc(S.active));
  let lastSep = false;
  for (const item of toolbarItems()) {
    if (item.type === "sep") {
      if (!lastSep) bar.appendChild(el("span", { class: "sep" }));
      lastSep = true;
      continue;
    }
    lastSep = false;
    if (item.type === "build") {
      const it = menuItem(item.id);
      if (!it || !it.command) continue;   // not defined for this project
      const full = it.label.replace(/_/g, "");
      const title = full + (BUILD_KEYS[item.id] ? " (" + BUILD_KEYS[item.id] + ")" : "") + "\n" + it.command;
      toolbarEntries.push({ item, el: add(item.id, item.icon || "play", item.label || full, title,
                                          () => runBuild(item.id)) });
    } else if (item.type === "action") {
      const a = TOOL_ACTIONS[item.action];
      if (!a) continue;
      toolbarEntries.push({ item, el: add(item.action, item.icon || a.icon, item.label || a.label, a.title, a.run) });
    } else if (item.type === "search") {
      const box = el("input", { type: "search", class: "tb-search", placeholder: "Search",
        title: "Find the next match (Enter), or the previous one (Shift+Enter)" });
      box.addEventListener("keydown", (e) => {
        if (e.key === "Enter") {
          e.preventDefault();
          if (!S.active) return;
          const found = CE.findText(view, box.value, e.shiftKey);
          box.classList.toggle("notfound", !found && box.value !== "");
        } else if (e.key === "Escape") {
          view.focus();
        }
      });
      box.addEventListener("input", () => box.classList.remove("notfound"));
      bar.appendChild(el("span", { class: "tb-box" }, box, el("span", { class: "label", text: "Search" })));
    } else if (item.type === "goto") {
      const box = el("input", { type: "text", inputmode: "numeric", class: "tb-goto", placeholder: "Line",
        title: "Go to line (Enter)" });
      box.addEventListener("keydown", (e) => {
        if (e.key === "Enter") {
          e.preventDefault();
          const n = parseInt(box.value, 10);
          if (S.active && n > 0) CE.gotoLine(view, n);
        } else if (e.key === "Escape") {
          view.focus();
        }
      });
      bar.appendChild(el("span", { class: "tb-box" }, box, el("span", { class: "label", text: "Line" })));
    }
  }
  updateToolbar();
}

function updateToolbar() {
  const has = !!S.active;
  for (const { item, el: b } of toolbarEntries) {
    let on = true;
    if (item.type === "fixed") {
      on = item.key === "new" || item.key === "open" || has;
    } else if (item.type === "build") {
      const it = menuItem(item.id);
      on = !S.job && !!it && !!it.command && (!needsFile(it) || has || !!S.project);
    } else if (item.type === "action") {
      const a = TOOL_ACTIONS[item.action];
      on = !a.enabled || a.enabled();
    }
    b.disabled = !on;
  }
  $("stop-job").disabled = !S.job;
}

// View -> Customize Toolbar
async function customizeToolbar() {
  let items = toolbarItems().map((x) => Object.assign({}, x));
  const choices = [
    { value: "sep", text: "── Separator ──" },
    { value: "search", text: "Search box" },
    { value: "goto", text: "Go to line box" },
    ...S.menu.filter((m) => m.command).map((m) => ({
      value: "build:" + m.id, text: "Build: " + m.label.replace(/_/g, "") + " (" + m.id + ")",
    })),
    ...Object.entries(TOOL_ACTIONS).map(([k, a]) => ({ value: "action:" + k, text: a.label })),
  ];
  // build commands not defined for the current project still keep their place
  for (const it of items) {
    if (it.type === "build" && !choices.some((c) => c.value === "build:" + it.id)) {
      choices.push({ value: "build:" + it.id, text: "Build: " + it.id + " (not defined)" });
    }
  }
  const valueOf = (it) => (it.type === "build" ? "build:" + it.id : it.type === "action" ? "action:" + it.action : it.type);
  const defaultLabel = (v) => {
    if (v.startsWith("action:")) return TOOL_ACTIONS[v.slice(7)].label;
    if (v.startsWith("build:")) { const m = menuItem(v.slice(6)); return m ? m.label.replace(/_/g, "").split(" ")[0] : ""; }
    return "";
  };
  const defaultIcon = (v) => (v.startsWith("action:") ? TOOL_ACTIONS[v.slice(7)].icon : "play");
  const iconNames = Object.keys(ICONS);
  const table = el("table", { class: "build" });
  const render = () => {
    table.textContent = "";
    table.appendChild(el("tr", null, el("th"), el("th", { text: "Item" }), el("th", { text: "Label" }),
                         el("th", { text: "Icon" }), el("th")));
    items.forEach((it, i) => {
      const sel = el("select", null, choices.map((c) => el("option", { value: c.value, text: c.text })));
      sel.value = valueOf(it);
      const isButton = it.type === "build" || it.type === "action";
      const lbl = el("input", { type: "text", class: "lbl", value: it.label || "", disabled: !isButton });
      const ic = el("select", { disabled: !isButton }, iconNames.map((n) => el("option", { value: n, text: n })));
      ic.value = it.icon || (isButton ? defaultIcon(sel.value) : "play");
      const preview = el("span", { class: "icon-preview" }, isButton ? icon(ic.value) : null);
      sel.addEventListener("change", () => {
        const v = sel.value;
        if (v.startsWith("build:")) items[i] = { type: "build", id: v.slice(6), label: defaultLabel(v), icon: defaultIcon(v) };
        else if (v.startsWith("action:")) items[i] = { type: "action", action: v.slice(7), label: defaultLabel(v), icon: defaultIcon(v) };
        else items[i] = { type: v };
        render();
      });
      lbl.addEventListener("input", () => { it.label = lbl.value; });
      ic.addEventListener("change", () => { it.icon = ic.value; render(); });
      const move = (d) => {
        const j = i + d;
        if (j < 0 || j >= items.length) return;
        [items[i], items[j]] = [items[j], items[i]];
        render();
      };
      table.appendChild(el("tr", null,
        el("td", { style: "white-space:nowrap" },
          el("button", { class: "small", text: "▲", title: "Move up", disabled: i === 0, onclick: () => move(-1) }),
          el("button", { class: "small", text: "▼", title: "Move down", disabled: i === items.length - 1, onclick: () => move(1) })),
        el("td", null, sel), el("td", null, isButton ? lbl : null),
        el("td", { style: "white-space:nowrap" }, isButton ? [preview, " ", ic] : null),
        el("td", null, el("button", { class: "small", text: "✕", title: "Remove",
          onclick: () => { items.splice(i, 1); render(); } }))));
    });
  };
  render();
  const addBtn = el("button", { text: "Add Item", onclick: () => {
    items.push({ type: "action", action: "prefs", label: "Preferences", icon: "gear" });
    render();
  } });
  const resetBtn = el("button", { text: "Reset to Defaults", onclick: () => {
    items = DEFAULT_TOOLBAR.map((x) => Object.assign({}, x));
    render();
  } });
  const r = await modal("Customize Toolbar", [
    el("div", { class: "hint", style: "margin:0", text:
      "These items follow New, Open, Save, Save All and Close. A Build item runs that Build menu " +
      "command; change the commands themselves in Project → Properties → Build." }),
    table, el("div", { style: "display:flex; gap:6px" }, addBtn, resetBtn),
  ], ["Cancel", "OK"], "OK");
  if (r !== "OK") return;
  setUi({ toolbarItems: items });
  buildToolbar();
}

// ---------------------------------------------------------------------
// misc commands
// ---------------------------------------------------------------------

async function openFileDialog() {
  const paths = await fileDialog({ title: "Open File", mode: "multi", dir: defaultDir() });
  if (!paths) return;
  for (const p of paths) await openFile(p);
}

async function goToLine() {
  if (!S.active) return;
  const v = await promptDialog("Go to Line", "Line number:", String(CE.cursorInfo(view.state).line));
  if (v && +v > 0) CE.gotoLine(view, +v);
}

function jumpError(dir) {
  const items = [...$("pane-compiler").querySelectorAll(".err, .warn")];
  if (!items.length) return;
  let i = items.findIndex((x) => x.classList.contains("current"));
  items.forEach((x) => x.classList.remove("current"));
  i = i < 0 ? (dir > 0 ? 0 : items.length - 1) : (i + dir + items.length) % items.length;
  items[i].classList.add("current");
  items[i].scrollIntoView({ block: "nearest" });
  items[i].click();
}

function zoom(d) {
  const size = d === 0 ? CE.defaultSettings.fontSize
    : Math.max(6, Math.min(40, (S.settings.fontSize || 13) + d));
  setSettings({ fontSize: size });
}

function toggleSidebar() {
  const hidden = $("sidebar").classList.toggle("hidden");
  $("side-splitter").classList.toggle("hidden", hidden);
}

function toggleBottom(show) {
  const b = $("bottom");
  const hide = show === undefined ? !b.classList.contains("hidden") : !show;
  b.classList.toggle("hidden", hide);
  $("bottom-splitter").classList.toggle("hidden", hide);
}

// ---------------------------------------------------------------------
// help: keyboard shortcuts
// ---------------------------------------------------------------------

const SHORTCUTS = [
  ["File", [
    ["Ctrl+N", "New file"], ["Ctrl+O", "Open file"], ["Ctrl+S", "Save"], ["Ctrl+Shift+S", "Save all"],
    ["Ctrl+W", "Close file"], ["Ctrl+Shift+W", "Close all files"],
    ["Ctrl+Tab, Ctrl+PageDown", "Next tab"], ["Ctrl+Shift+Tab, Ctrl+PageUp", "Previous tab"],
  ]],
  ["Editing", [
    ["Ctrl+Z", "Undo"], ["Ctrl+Y, Ctrl+Shift+Z", "Redo"], ["Ctrl+X / Ctrl+C / Ctrl+V", "Cut / copy / paste"],
    ["Ctrl+A", "Select all"], ["Tab / Shift+Tab", "Indent / unindent the selected lines"],
    ["Ctrl+/", "Comment or uncomment the selected lines"],
    ["Alt+Up / Alt+Down", "Move the current line up / down"],
    ["Shift+Alt+Up / Shift+Alt+Down", "Copy the current line up / down"],
    ["Ctrl+Shift+K", "Delete the current line"],
    ["Ctrl+[ / Ctrl+]", "Unindent / indent the current line"],
    ["Ctrl+Alt+\\", "Re-indent the selected lines"],
    ["Alt+A", "Comment or uncomment the selection as a block (/* */)"],
    ["Ctrl+Enter", "Insert a blank line below the current line"],
    ["Ctrl+Shift+[ / Ctrl+Shift+]", "Fold / unfold the current block"],
    ["Ctrl+Alt+[ / Ctrl+Alt+]", "Fold / unfold all blocks"],
    ["Ctrl+Alt+P", "Preferences"],
  ]],
  ["Search", [
    ["Ctrl+F", "Find and replace"], ["F3 / Shift+F3", "Find next / previous (with the search panel open)"],
    ["Ctrl+L", "Go to line"], ["Escape", "Close the search panel"],
    ["Ctrl+Shift+\\", "Jump to the matching bracket"],
  ]],
  ["Selection", [
    ["Ctrl+I", "Select the enclosing word, expression, statement or block (repeat to widen)"],
    ["Ctrl+D", "Add the next occurrence of the selected text to the selection"],
    ["Ctrl+Shift+L", "Select all occurrences of the selected text"],
    ["Alt+L", "Select the current line"],
    ["Ctrl+U / Alt+U", "Undo / redo the last selection change"],
    ["Ctrl+Alt+Up / Ctrl+Alt+Down", "Add a cursor on the line above / below"],
    ["Ctrl+click", "Add a cursor"],
    ["Alt+drag", "Select a rectangular block"],
    ["Escape", "Go back to a single cursor"],
  ]],
  ["Build", [
    ["F8", "Compile File"], ["F9", "Build File"], ["Shift+F9", "Make"], ["F5", "Download and Execute"],
    ["F4 / Shift+F4", "Next / previous compiler error"],
  ]],
  ["View", [
    ["F6", "Show or hide the sidebar"], ["F7", "Show or hide the message window"],
    ["Ctrl++ / Ctrl+- / Ctrl+0", "Zoom in / out / normal size"],
  ]],
  ["Help", [["Ctrl+F1", "Keyboard shortcuts (this list)"]]],
];

async function keyboardShortcuts() {
  const table = el("table", { class: "info" });
  for (const [group, keys] of SHORTCUTS) {
    table.appendChild(el("tr", null, el("td", { class: "group", colspan: "2", text: group })));
    for (const [k, what] of keys) {
      table.appendChild(el("tr", null, el("td", { class: "key", text: k }), el("td", { text: what })));
    }
  }
  await modal("Keyboard Shortcuts", [el("div", { class: "info-scroll" }, table)], ["Close"], "Close");
}

// ---------------------------------------------------------------------
// file and project statistics
// ---------------------------------------------------------------------

// path relative to a folder, if it is inside it
function relativeTo(path, base) {
  const p = norm(path), b = norm(base).replace(/\/$/, "") + "/";
  const inside = S.info && S.info.platform === "windows"
    ? p.toLowerCase().startsWith(b.toLowerCase()) : p.startsWith(b);
  return inside ? nativePath(p.slice(b.length)) : nativePath(p);
}

function textStats(text) {
  const lines = text === "" ? 0 : text.split("\n").length - (text.endsWith("\n") ? 1 : 0);
  let blank = 0;
  for (const l of text.split("\n")) if (!l.trim()) blank++;
  if (text.endsWith("\n")) blank--;           // the empty "line" after the last newline
  const words = (text.match(/\S+/g) || []).length;
  const chars = [...text].length;
  const bytes = new TextEncoder().encode(text).length;
  return { lines, blank: Math.max(0, blank), words, chars, bytes };
}

function statsTable(rows, total) {
  const n = (v) => v.toLocaleString();
  const table = el("table", { class: "info stats" },
    el("tr", null, ...["File", "Lines", "Blank", "Words", "Characters", "Bytes"].map((h) => el("th", { text: h }))));
  for (const r of rows) {
    table.appendChild(el("tr", null, el("td", { text: r.name, title: r.title || "" }),
      ...(r.error ? [el("td", { colspan: "5", class: "err", text: r.error })]
        : [r.lines, r.blank, r.words, r.chars, r.bytes].map((v) => el("td", { class: "num", text: n(v) })))));
  }
  if (total) {
    table.appendChild(el("tr", { class: "total" }, el("td", { text: total.name }),
      ...[total.lines, total.blank, total.words, total.chars, total.bytes].map((v) => el("td", { class: "num", text: n(v) }))));
  }
  return table;
}

async function fileStatistics() {
  if (!S.active) return;
  const doc = S.active;
  const text = (doc === S.active ? view.state.doc : doc.state.doc).toString();
  const st = textStats(text);
  const sel = view.state.selection.main;
  const rows = [Object.assign({ name: doc.name, title: doc.path ? nativePath(doc.path) : "" }, st)];
  if (!sel.empty) {
    rows.push(Object.assign({ name: "(selection)" }, textStats(view.state.sliceDoc(sel.from, sel.to))));
  }
  const content = [statsTable(rows)];
  if (doc.dirty) content.push(el("p", { class: "hint", text: "Includes changes that have not been saved yet." }));
  await modal("File Statistics", content, ["Close"], "Close");
}

async function projectStatistics() {
  const members = projectMembers();
  if (!S.project) return;
  if (!members.length) {
    await modal("Project Statistics", [el("p", { text: "This project has no files. Use Project → Add Files… to add some." })], ["Close"], "Close");
    return;
  }
  const rows = [];
  const total = { name: "Total (" + members.length + " files)", lines: 0, blank: 0, words: 0, chars: 0, bytes: 0 };
  let unsaved = false;
  for (const m of members) {
    const name = relativeTo(m, S.project.base_dir);
    const open = S.docs.find((d) => d.path && samePath(d.path, m));
    let text = null, error = null;
    if (open) {
      text = (open === S.active ? view.state.doc : open.state.doc).toString();
      if (open.dirty) unsaved = true;
    } else {
      try {
        const r = await api("GET", "/api/file?recent=0&path=" + q(m));
        text = r.content;
      } catch (e) {
        error = e.message;
      }
    }
    if (text === null) { rows.push({ name, title: nativePath(m), error }); continue; }
    const st = textStats(text);
    for (const k of ["lines", "blank", "words", "chars", "bytes"]) total[k] += st[k];
    rows.push(Object.assign({ name, title: nativePath(m) }, st));
  }
  const content = [el("div", { class: "info-scroll" }, statsTable(rows, total))];
  if (unsaved) content.push(el("p", { class: "hint", text: "Open files include changes that have not been saved yet." }));
  await modal("Project Statistics: " + S.project.name, content, ["Close"], "Close");
}

// open a PDF document from the IDE's folder (or Catalina's documents
// folder) in a new browser tab
function openDocument(name) {
  const w = window.open("/docs/" + encodeURIComponent(name), "_blank");
  if (!w) errorMessage("The browser blocked the new tab. Allow pop-ups for this page and try again.");
}

async function about() {
  await modal("About Catalina IDE", [
    el("p", { text: "Catalina IDE " + S.info.version + " (" + S.info.platform + ")" }),
    el("p", { text: "A browser-based IDE for Catalina, after Catalina's version of Geany." }),
    el("p", { text: "LCCDIR: " + (S.info.lccdir || "(not set)") }),
  ], ["OK"], "OK");
}

async function quit() {
  if (S.active) S.active.state = view.state;
  if (S.docs.some(isDirty) && !confirm("Some files are not saved. Stop the IDE anyway?")) return;
  await saveSession();
  await api("POST", "/api/shutdown").catch(() => null);
  document.body.textContent = "";
  document.body.appendChild(el("p", { style: "padding:40px", text: "The Catalina IDE has stopped. You can close this tab." }));
}

// Edit -> Preferences (View -> Editor Font opens it at the font)
async function preferences(focus) {
  const c = Object.assign({}, S.settings);
  const fonts = installedFonts();
  const fontSel = el("select", null,
    el("option", { value: "", text: "Default monospace" }),
    fonts.map((f) => el("option", { value: f, text: f })),
    el("option", { value: "__custom", text: "Other…" }));
  const fontCustom = el("input", { type: "text", size: 24, placeholder: "Font name" });
  if (!c.fontFamily) fontSel.value = "";
  else if (fonts.includes(c.fontFamily)) fontSel.value = c.fontFamily;
  else { fontSel.value = "__custom"; fontCustom.value = c.fontFamily; }
  const size = el("input", { type: "number", min: 6, max: 40, value: c.fontSize, style: "width:70px" });
  const preview = el("div", { class: "font-preview", text: "int main(void) {\n   printf(\"Hello, Propeller %d\\n\", 0x1F);\n}" });
  const theme = el("select", null,
    el("option", { value: "light", text: "Light (black on white)" }),
    el("option", { value: "dark", text: "Dark (white on black)" }));
  theme.value = c.theme;
  const toolbar = el("select", null,
    el("option", { value: "both", text: "Icons and text" }),
    el("option", { value: "icons", text: "Icons only" }));
  toolbar.value = S.ui.toolbar;
  const num = (v, min, max) => el("input", { type: "number", min, max, value: v, style: "width:70px" });
  const tabSize = num(c.tabSize, 1, 16);
  const indentWidth = num(c.indentWidth, 1, 16);
  const longLine = num(c.longLine, 0, 400);
  const useTabs = el("select", null, el("option", { value: "0", text: "Spaces" }), el("option", { value: "1", text: "Tabs" }));
  useTabs.value = c.useTabs ? "1" : "0";
  const check = (key, label) => {
    const box = el("input", { type: "checkbox", checked: c[key] });
    box.dataset.key = key;
    return el("label", { style: "text-align:left" }, box, " " + label);
  };
  const checks = el("div", { style: "display:grid; grid-template-columns: 1fr 1fr; gap: 4px 16px; grid-column: 2" },
    check("lineNumbers", "Show line numbers"), check("foldMargin", "Show fold margin"),
    check("whitespace", "Show white space"), check("activeLine", "Highlight current line"),
    check("wrap", "Line wrapping"), check("closeBrackets", "Auto-close brackets and quotes"));
  const terminal = el("input", { type: "text", size: 50, value: (S.prefs && S.prefs.terminal) || "" });

  const fontName = () => (fontSel.value === "__custom" ? fontCustom.value.trim() : fontSel.value);
  const updatePreview = () => {
    const f = fontName();
    preview.style.fontFamily = f ? `"${f}", monospace` : "Consolas, 'DejaVu Sans Mono', Menlo, monospace";
    preview.style.fontSize = (+size.value || 13) + "px";
    fontCustom.style.display = fontSel.value === "__custom" ? "" : "none";
  };
  for (const x of [fontSel, fontCustom, size]) x.addEventListener("input", updatePreview);
  fontSel.addEventListener("change", updatePreview);
  updatePreview();

  const form = el("div", { class: "form" },
    el("label", { text: "Color scheme:" }), theme,
    el("label", { text: "Editor font:" }), el("div", { class: "filedlg-path" }, fontSel, fontCustom),
    el("label", { text: "Font size:" }), size,
    el("label", { class: "top", text: "Preview:" }), preview,
    el("label", { text: "Toolbar:" }), toolbar,
    el("label", { text: "Indent with:" }), useTabs,
    el("label", { text: "Indent width:" }), indentWidth,
    el("label", { text: "Tab width:" }), tabSize,
    el("label", { text: "Long line marker:" }), longLine,
    el("div", { class: "hint", text: "Column for the vertical marker line, or 0 for none." }),
    el("label", { class: "top", text: "Show:" }), checks,
    el("label", { text: "Terminal command:" }), terminal,
    el("div", { class: "hint", text: "Used for commands that run in their own window. %c is the script to run." }));
  const r = await modal("Preferences", [form], ["Cancel", "OK"], "OK", {
    onOpen: () => { if (focus === "font") fontSel.focus(); },
  });
  if (r !== "OK") return;
  const changes = {
    theme: theme.value, fontFamily: fontName(), fontSize: Math.max(6, Math.min(40, +size.value || 13)),
    useTabs: useTabs.value === "1", indentWidth: Math.max(1, +indentWidth.value || 4),
    tabSize: Math.max(1, +tabSize.value || 8), longLine: Math.max(0, Math.floor(+longLine.value || 0)),
  };
  for (const box of checks.querySelectorAll("input[type=checkbox]")) changes[box.dataset.key] = box.checked;
  if (changes.longLine) S.lastLongLine = changes.longLine;
  S.ui.toolbar = toolbar.value;
  setSettings(changes);
  if (S.prefs && terminal.value.trim() && terminal.value !== S.prefs.terminal) {
    S.prefs = await api("PUT", "/api/prefs", { terminal: terminal.value.trim() }).catch((e) => {
      errorMessage(e.message); return S.prefs;
    });
  }
}

// ---------------------------------------------------------------------
// dialogs
// ---------------------------------------------------------------------

// show a modal dialog; resolves with the label of the button pressed
// (or null if cancelled with Escape)
function modal(title, content, buttons, defaultButton, opts = {}) {
  return new Promise((resolve) => {
    const prevFocus = document.activeElement;
    const btns = el("div", { class: "buttons" });
    const back = el("div", { class: "modal-back" });
    const box = el("div", { class: "modal", role: "dialog", "aria-label": title },
      el("h2", { text: title }), el("div", { class: "body" }, content), btns);
    const finish = (v) => {
      if (opts.validate && v === defaultButton && !opts.validate()) return;
      back.remove();
      document.removeEventListener("keydown", onKey, true);
      if (prevFocus && prevFocus.focus) prevFocus.focus();
      resolve(v);
    };
    for (const b of buttons) {
      btns.appendChild(el("button", {
        class: b === defaultButton ? "primary" : null, text: b, onclick: () => finish(b),
      }));
    }
    const onKey = (e) => {
      if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); finish(null); }
      else if (e.key === "Enter" && defaultButton && e.target.tagName !== "TEXTAREA" &&
               e.target.tagName !== "BUTTON") {
        e.preventDefault(); e.stopPropagation(); finish(defaultButton);
      }
    };
    document.addEventListener("keydown", onKey, true);
    back.appendChild(box);
    document.body.appendChild(back);
    const first = box.querySelector("input, textarea, select") || btns.lastChild;
    if (first) { first.focus(); if (first.select) first.select(); }
    if (opts.onOpen) opts.onOpen(finish);
  });
}

async function choiceDialog(title, text, buttons) {
  return modal(title, [el("p", { text })], buttons, buttons[0]);
}

async function promptDialog(title, label, value) {
  const input = el("input", { type: "text", value, size: 40 });
  const r = await modal(title, [el("label", { text: label }), input], ["Cancel", "OK"], "OK");
  return r === "OK" ? input.value : null;
}

async function formDialog(title, fields, okLabel) {
  const inputs = {};
  const form = el("div", { class: "form" });
  for (const f of fields) {
    const input = f.type === "textarea"
      ? el("textarea", { rows: 4, cols: 50 })
      : el("input", { type: "text", value: f.value, size: 44 });
    if (f.type === "textarea") input.value = f.value;
    inputs[f.name] = input;
    form.appendChild(el("label", { class: f.type === "textarea" ? "top" : null, text: f.label }));
    if (f.browse) {
      form.appendChild(el("div", { class: "filedlg-path" }, input, el("button", {
        text: "…", title: "Browse",
        onclick: async () => {
          const d = await fileDialog({ title: "Choose Folder", mode: "dir", dir: input.value || defaultDir() });
          if (d) input.value = nativePath(d);
        },
      })));
    } else {
      form.appendChild(input);
    }
    if (f.hint) form.appendChild(el("div", { class: "hint", text: f.hint }));
  }
  const r = await modal(title, [form], ["Cancel", okLabel || "OK"], okLabel || "OK");
  if (r !== (okLabel || "OK")) return null;
  const out = {};
  for (const [k, v] of Object.entries(inputs)) out[k] = v.value;
  return out;
}

// A file chooser that browses the computer the server runs on.
// mode: "open" (one file), "multi" (several), "save" (name a file),
// "dir" (choose a folder). Resolves with a path, a list of paths, or null.
function fileDialog({ title, mode, dir, name, filter }) {
  const pathInput = el("input", { type: "text" });
  const nameInput = el("input", { type: "text", value: name || "", size: 40 });
  const list = el("ul", { class: "list filedlg-list" });
  const places = el("ul", { class: "list filedlg-places" });
  const showAll = el("input", { type: "checkbox", checked: !filter });
  let current = norm(dir);
  let selected = new Set();
  let entries = [];
  let finishFn = null;

  async function load(path) {
    let d;
    try {
      d = await api("GET", "/api/dir?path=" + q(path));
    } catch (e) {
      list.textContent = "";
      list.appendChild(el("li", { class: "empty", text: e.message }));
      return;
    }
    current = d.path;
    pathInput.value = nativePath(d.path);
    markPlace();
    selected = new Set();
    entries = d.entries;
    render(d);
  }

  function render(d) {
    list.textContent = "";
    list.appendChild(el("li", { class: "dir", text: "..", ondblclick: () => load(d.parent) }));
    for (const e of entries) {
      if (e.name.startsWith(".")) continue;
      if (!e.dir && filter && !showAll.checked && !filter.test(e.name)) continue;
      if (!e.dir && mode === "dir") continue;
      const full = join(d.path, e.name);
      const li = el("li", {
        class: e.dir ? "dir" : /\.geany$/i.test(e.name) ? "project" : "file", text: e.name,
        onclick: (ev) => {
          if (e.dir) return;
          if (mode === "multi" && (ev.ctrlKey || ev.metaKey)) {
            if (selected.has(full)) selected.delete(full); else selected.add(full);
          } else {
            selected = new Set([full]);
          }
          for (const x of list.children) x.classList.toggle("selected", selected.has(x.dataset.path));
          if (mode === "save") nameInput.value = e.name;
        },
        ondblclick: () => {
          if (e.dir) load(full);
          else if (mode !== "dir") { selected = new Set([full]); if (mode === "save") nameInput.value = e.name; finishFn("OK"); }
        },
      });
      li.dataset.path = full;
      list.appendChild(li);
    }
  }

  // the Places list on the left: the project folder, home, Catalina and
  // the drives (Windows) or mounted media (Linux), as in Geany's dialogs
  function markPlace() {
    let best = null;
    for (const li of places.children) {
      const p = li.dataset.path;
      if (!p) continue;
      const pre = p.endsWith("/") ? p : p + "/";
      const cur = current.endsWith("/") ? current : current + "/";
      const inside = S.info && S.info.platform === "windows"
        ? cur.toLowerCase().startsWith(pre.toLowerCase()) : cur.startsWith(pre);
      if (inside && (!best || p.length > best.dataset.path.length)) best = li;
    }
    for (const li of places.children) li.classList.toggle("selected", li === best);
  }
  async function loadPlaces() {
    let list = [];
    try { list = (await api("GET", "/api/places")).places; } catch (e) { /* none */ }
    if (S.project && S.project.base_dir) {
      list.unshift({ path: norm(S.project.base_dir), name: "Project", kind: "project" });
    }
    places.textContent = "";
    let lastKind = null;
    for (const p of list) {
      const drive = !["project", "home", "catalina"].includes(p.kind);
      if (drive && lastKind !== "drive") places.appendChild(el("li", { class: "sep" }));
      lastKind = drive ? "drive" : p.kind;
      const li = el("li", { class: "place place-" + p.kind, text: p.name, title: nativePath(p.path),
        onclick: () => load(p.path) });
      li.dataset.path = norm(p.path);
      places.appendChild(li);
    }
    markPlace();
  }

  pathInput.addEventListener("keydown", (e) => {
    if (e.key === "Enter") { e.preventDefault(); e.stopPropagation(); load(pathInput.value); }
  });
  showAll.addEventListener("change", () => load(current));

  const content = [
    el("div", { class: "filedlg-path" }, pathInput,
      el("button", { text: "Up", onclick: () => load(dirname(current)) }),
      mode !== "dir" && mode !== "save" ? null : el("button", { text: "New Folder", onclick: async () => {
        const n = await promptDialog("New Folder", "Folder name:", "");
        if (n) { await api("POST", "/api/mkdir", { path: join(current, n) }).catch((e) => errorMessage(e.message)); load(current); }
      } })),
    el("div", { class: "filedlg-body" }, places, list),
    mode === "save" ? el("div", { class: "filedlg-path" }, el("label", { text: "Name: " }), nameInput) : null,
    filter ? el("label", null, showAll, " Show all files") : null,
    mode === "multi" ? el("div", { class: "hint", style: "margin:0", text: "Ctrl+click to choose several files." }) : null,
  ];
  load(current);
  loadPlaces();
  const okLabel = mode === "save" ? "Save" : mode === "dir" ? "Choose" : "Open";
  return modal(title, content, ["Cancel", okLabel], okLabel, {
    onOpen: (finish) => { finishFn = (v) => finish(v === "OK" ? okLabel : v); },
  }).then((r) => {
    if (r !== okLabel) return null;
    if (mode === "save") {
      const n = nameInput.value.trim();
      if (!n) return null;
      return isAbs(n) ? norm(n) : join(current, n);
    }
    if (mode === "dir") {
      const sel = [...selected][0];
      return sel || current;
    }
    if (!selected.size) return null;
    return mode === "multi" ? [...selected] : [...selected][0];
  });
}

// ---------------------------------------------------------------------
// splitters
// ---------------------------------------------------------------------

function makeSplitter(splitter, target, horizontal) {
  splitter.addEventListener("mousedown", (e) => {
    e.preventDefault();
    const start = horizontal ? e.clientY : e.clientX;
    const size = horizontal ? target.offsetHeight : target.offsetWidth;
    const move = (ev) => {
      const d = (horizontal ? ev.clientY : ev.clientX) - start;
      const v = horizontal ? size - d : size + d;
      if (horizontal) target.style.height = Math.max(60, Math.min(window.innerHeight - 150, v)) + "px";
      else target.style.width = Math.max(120, Math.min(window.innerWidth - 300, v)) + "px";
    };
    const up = () => {
      document.removeEventListener("mousemove", move);
      document.removeEventListener("mouseup", up);
      view.requestMeasure();
    };
    document.addEventListener("mousemove", move);
    document.addEventListener("mouseup", up);
  });
}

// ---------------------------------------------------------------------
// keyboard shortcuts (Geany's defaults where they exist)
// ---------------------------------------------------------------------

function onKey(e) {
  if (document.querySelector(".modal-back")) return;
  const ctrl = e.ctrlKey || e.metaKey;
  const k = e.key;
  const run = (fn) => { e.preventDefault(); Promise.resolve(fn()).catch((err) => errorMessage(err.message)); };
  if (ctrl && !e.shiftKey && (k === "s" || k === "S")) return run(() => saveDoc(S.active));
  if (ctrl && e.shiftKey && (k === "s" || k === "S")) return run(saveAll);
  if (ctrl && !e.shiftKey && (k === "o" || k === "O")) return run(openFileDialog);
  if (ctrl && !e.shiftKey && (k === "n" || k === "N")) return run(newFile);
  if (ctrl && !e.shiftKey && (k === "w" || k === "W")) return run(() => closeDoc(S.active));
  if (ctrl && e.shiftKey && (k === "w" || k === "W")) return run(closeAll);
  if (ctrl && (k === "l" || k === "L")) return run(goToLine);
  if (ctrl && e.altKey && (k === "p" || k === "P")) return run(() => preferences());
  if (ctrl && (k === "=" || k === "+")) return run(() => zoom(1));
  if (ctrl && k === "-") return run(() => zoom(-1));
  if (ctrl && k === "0") return run(() => zoom(0));
  if (ctrl && k === "PageDown" || ctrl && k === "Tab" && !e.shiftKey) {
    return run(() => { if (S.docs.length) activate(S.docs[(S.docs.indexOf(S.active) + 1) % S.docs.length]); });
  }
  if (ctrl && k === "PageUp" || ctrl && k === "Tab" && e.shiftKey) {
    return run(() => { if (S.docs.length) activate(S.docs[(S.docs.indexOf(S.active) - 1 + S.docs.length) % S.docs.length]); });
  }
  if (k === "F8" && !ctrl) return run(() => runBuild("FT_00"));
  if (k === "F9" && !e.shiftKey && !ctrl) return run(() => runBuild("FT_01"));
  if (k === "F9" && e.shiftKey) return run(() => runBuild("NF_00"));
  if (k === "F5" && !ctrl) return run(() => runBuild("EX_00"));
  if (k === "F4") return run(() => jumpError(e.shiftKey ? -1 : 1));
  if (ctrl && k === "F1") return run(keyboardShortcuts);
  if (k === "F6") return run(toggleSidebar);
  if (k === "F7") return run(() => toggleBottom());
  if (k === "Escape") closeMenus();
}

// ---------------------------------------------------------------------
// start up
// ---------------------------------------------------------------------

async function start() {
  S.settings = Object.assign({}, CE.defaultSettings);
  view = CE.createView($("editor-host"), {
    onChange: onDocChange,
    onCursor: updateStatus,
  });
  for (const b of $("side-tabs").querySelectorAll("button")) {
    b.addEventListener("click", () => showSide(b.dataset.pane));
  }
  window.addEventListener("focus", () => refreshFiles());
  for (const b of $("bottom-tabs").querySelectorAll("button[data-pane]")) {
    b.addEventListener("click", () => showBottom(b.dataset.pane));
  }
  $("stop-job").addEventListener("click", stopJob);
  $("clear-output").addEventListener("click", () => {
    const active = $("bottom").querySelector(".output.active");
    if (active) active.textContent = "";
  });
  $("proj-add-current").addEventListener("click", () => S.active && S.active.path && addFilesToProject([S.active.path]));
  $("proj-add-files").addEventListener("click", addFilesDialog);
  $("proj-remove").addEventListener("click", removeFromProject);
  $("menu-backdrop").addEventListener("mousedown", closeMenus);
  makeSplitter($("side-splitter"), $("sidebar"), false);
  makeSplitter($("bottom-splitter"), $("bottom"), true);
  document.addEventListener("keydown", onKey);
  window.addEventListener("beforeunload", (e) => {
    if (S.active) S.active.state = view.state;
    if (S.docs.some(isDirty)) { e.preventDefault(); e.returnValue = ""; }
  });

  S.info = await api("GET", "/api/info");
  S.prefs = await api("GET", "/api/prefs");
  Object.assign(S.settings, S.prefs.editor || {});
  Object.assign(S.ui, S.prefs.ui || {});
  if (S.settings.longLine) S.lastLongLine = S.settings.longLine;
  applyTheme();
  CE.reconfigure(view, S.settings);
  message("Catalina IDE " + S.info.version + " on " + S.info.platform +
          (S.info.lccdir ? " (LCCDIR=" + nativePath(S.info.lccdir) + ")" : " (LCCDIR is not set)"));
  await loadMenu();
  buildMenus();
  renderTabs();
  updateChrome();

  const open = S.info.open;
  if (open && /\.geany$/i.test(open)) {
    await openProject(open);
  } else if (open) {
    const st = await api("GET", "/api/dir?path=" + q(open)).catch(() => null);
    if (st) { S.filesDir = null; showSide("files"); await showDir(open); }
    else await openFile(open);
  } else if (S.prefs.session && S.prefs.session.length) {
    for (const p of S.prefs.session) await openFile(p).catch(() => null);
  }
}

start().catch((e) => errorMessage("Start up failed: " + e.message));
