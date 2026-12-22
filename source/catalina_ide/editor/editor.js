// editor.js - the code editor used by the Catalina IDE front end.
//
// This bundles CodeMirror 6 with the languages the IDE needs (C, PASM,
// Lua) into one file, catalina_ide/www/codemirror.js, which works
// offline. Rebuild it with "npm install && npm run build" in this folder.
// The bundle defines window.CatalinaEditor.

import { EditorState, Compartment } from "@codemirror/state";
import {
  EditorView, keymap, lineNumbers, highlightActiveLine,
  highlightActiveLineGutter, highlightSpecialChars, drawSelection,
  rectangularSelection, crosshairCursor, dropCursor, highlightWhitespace,
} from "@codemirror/view";
import {
  defaultKeymap, history, historyKeymap, indentWithTab, undo, redo,
} from "@codemirror/commands";
import {
  syntaxHighlighting, defaultHighlightStyle, indentOnInput, bracketMatching,
  foldGutter, foldKeymap, StreamLanguage, indentUnit, syntaxTree,
  ensureSyntaxTree,
} from "@codemirror/language";
import {
  search, searchKeymap, highlightSelectionMatches, openSearchPanel,
  gotoLine, SearchCursor,
} from "@codemirror/search";
import { lintGutter, setDiagnostics } from "@codemirror/lint";
import { closeBrackets, closeBracketsKeymap } from "@codemirror/autocomplete";
import { oneDark } from "@codemirror/theme-one-dark";
import { cpp } from "@codemirror/lang-cpp";
import { lua } from "@codemirror/legacy-modes/mode/lua";
import { shell } from "@codemirror/legacy-modes/mode/shell";
import { pasm } from "./pasm.js";

const languages = {
  c: { name: "C", make: () => cpp() },
  pasm: { name: "PASM", make: () => StreamLanguage.define(pasm) },
  lua: { name: "Lua", make: () => StreamLanguage.define(lua) },
  shell: { name: "Shell", make: () => StreamLanguage.define(shell) },
  text: { name: "Text", make: () => [] },
};

const extensions = {
  c: "c", h: "c", cpp: "c", hpp: "c", cc: "c", inc: "c",
  s: "pasm", S: "pasm", spin: "pasm", spin2: "pasm", pasm: "pasm",
  p2asm: "pasm", asm: "pasm", lst: "pasm",
  lua: "lua",
  sh: "shell", bash: "shell",
};

function languageFor(filename) {
  const base = filename.split(/[\\/]/).pop();
  if (/^makefile/i.test(base)) return "shell";
  const m = base.match(/\.([^.]+)$/);
  if (!m) return "text";
  return extensions[m[1]] || extensions[m[1].toLowerCase()] || "text";
}

// Editor settings. Each group is in its own compartment, so settings can
// be changed in open documents without losing their undo history.
const defaultSettings = {
  theme: "light",          // "light" or "dark"
  fontFamily: "",          // "" = the default monospace font list
  fontSize: 13,
  lineNumbers: true,
  foldMargin: true,
  wrap: false,
  whitespace: false,
  activeLine: true,
  tabSize: 8,
  indentWidth: 4,
  useTabs: false,
  longLine: 72,            // column of the long line marker, 0 for none
  closeBrackets: false,
};

const DEFAULT_FONTS = "Consolas, 'DejaVu Sans Mono', Menlo, 'Liberation Mono', monospace";

const comps = {
  theme: new Compartment(), font: new Compartment(), gutters: new Compartment(),
  wrap: new Compartment(), whitespace: new Compartment(), activeLine: new Compartment(),
  indent: new Compartment(), longLine: new Compartment(), brackets: new Compartment(),
};

const lightTheme = EditorView.theme({
  ".cm-gutters": { backgroundColor: "#f4f4f4", borderRight: "1px solid #ddd", color: "#888" },
  // The current line colour must be see-through: it is drawn over the
  // selection, so a solid colour hides the selected text on that line
  // (and on every line of a rectangular selection).
  ".cm-activeLine": { backgroundColor: "rgba(30, 90, 200, 0.06)" },
  ".cm-activeLineGutter": { backgroundColor: "#e6ecf5" },
  ".cm-selectionBackground": { backgroundColor: "#d9d9d9" },
  "&.cm-focused > .cm-scroller > .cm-selectionLayer .cm-selectionBackground": { backgroundColor: "#b3d4fc" },
  "&": { "--cm-ruler-color": "#e2e2e2" },
}, { dark: false });

const darkExtras = EditorView.theme({
  "&": { "--cm-ruler-color": "#3b4048" },
  // One Dark's current line is very faint, so make it easier to see
  // (see-through, so that the selection shows through it)
  ".cm-activeLine": { backgroundColor: "rgba(255, 255, 255, 0.07)" },
  ".cm-activeLineGutter": { backgroundColor: "#3a404b", color: "#d7dae0" },
  // and One Dark's selection is close to the current line colour, so make
  // the selection stronger
  ".cm-selectionBackground": { backgroundColor: "#3e4451" },
  "&.cm-focused > .cm-scroller > .cm-selectionLayer .cm-selectionBackground": { backgroundColor: "#4b6aa0" },
}, { dark: true });

const baseTheme = EditorView.baseTheme({
  "&": { height: "100%" },
  "&.cm-focused": { outline: "none" },
  ".cm-content.cm-ruler": {
    backgroundImage: "linear-gradient(90deg, transparent calc(6px + var(--cm-ruler-col)), " +
      "var(--cm-ruler-color) calc(6px + var(--cm-ruler-col)), " +
      "var(--cm-ruler-color) calc(7px + var(--cm-ruler-col)), transparent calc(7px + var(--cm-ruler-col)))",
  },
});

function themeExt(s) {
  return s.theme === "dark"
    ? [darkExtras, oneDark]
    : [lightTheme, syntaxHighlighting(defaultHighlightStyle, { fallback: true })];
}

function fontExt(s) {
  return EditorView.theme({
    "&": { fontSize: (s.fontSize || 13) + "px" },
    ".cm-scroller": { fontFamily: s.fontFamily ? s.fontFamily + ", monospace" : DEFAULT_FONTS },
  });
}

function guttersExt(s) {
  return [
    s.lineNumbers ? [lineNumbers(), highlightActiveLineGutter()] : [],
    s.foldMargin ? foldGutter() : [],
    lintGutter(),
  ];
}

function indentExt(s) {
  return [
    EditorState.tabSize.of(s.tabSize || 8),
    indentUnit.of(s.useTabs ? "\t" : " ".repeat(s.indentWidth || 4)),
  ];
}

function longLineExt(s) {
  if (!s.longLine) return [];
  return EditorView.contentAttributes.of({
    class: "cm-ruler", style: "--cm-ruler-col: " + s.longLine + "ch",
  });
}

const settingParts = {
  theme: themeExt,
  font: fontExt,
  gutters: guttersExt,
  wrap: (s) => (s.wrap ? EditorView.lineWrapping : []),
  whitespace: (s) => (s.whitespace ? highlightWhitespace() : []),
  activeLine: (s) => (s.activeLine ? highlightActiveLine() : []),
  indent: indentExt,
  longLine: longLineExt,
  brackets: (s) => (s.closeBrackets ? [closeBrackets(), keymap.of(closeBracketsKeymap)] : []),
};

function fullSettings(s) {
  return Object.assign({}, defaultSettings, s || {});
}

function settingsExtensions(s) {
  s = fullSettings(s);
  return Object.keys(settingParts).map((k) => comps[k].of(settingParts[k](s)));
}

function settingsEffects(s) {
  s = fullSettings(s);
  return Object.keys(settingParts).map((k) => comps[k].reconfigure(settingParts[k](s)));
}

// apply settings to a state that is not in the view
function applySettings(state, s) {
  return state.update({ effects: settingsEffects(s) }).state;
}

// apply settings to the document in the view
function reconfigure(view, s) {
  view.dispatch({ effects: settingsEffects(s) });
}

function createState(doc, lang, settings) {
  const language = languages[lang] || languages.text;
  return EditorState.create({
    doc,
    extensions: [
      highlightSpecialChars(),
      history(),
      drawSelection(),
      dropCursor(),
      EditorState.allowMultipleSelections.of(true),
      indentOnInput(),
      bracketMatching(),
      rectangularSelection(),
      crosshairCursor(),
      highlightSelectionMatches(),
      search({ top: true }),
      keymap.of([
        ...defaultKeymap, ...searchKeymap, ...historyKeymap, ...foldKeymap,
        indentWithTab,
      ]),
      baseTheme,
      settingsExtensions(settings),
      language.make(),
    ],
  });
}

function createView(parent, { onChange, onCursor } = {}) {
  const view = new EditorView({
    parent,
    state: createState("", "text"),
    dispatch(tr) {
      view.update([tr]);
      if (tr.docChanged && onChange) onChange(view);
      if ((tr.selection || tr.docChanged) && onCursor) onCursor(view);
    },
  });
  return view;
}

function cursorInfo(state) {
  const pos = state.selection.main.head;
  const line = state.doc.lineAt(pos);
  return { line: line.number, col: pos - line.from + 1, lines: state.doc.lines };
}

function gotoLineNumber(view, lineNo, col) {
  const doc = view.state.doc;
  const n = Math.max(1, Math.min(lineNo, doc.lines));
  const line = doc.line(n);
  const pos = Math.min(line.from + Math.max(0, (col || 1) - 1), line.to);
  view.dispatch({
    selection: { anchor: pos },
    effects: EditorView.scrollIntoView(pos, { y: "center" }),
  });
  view.focus();
}

// show compiler messages as markers: [{line, severity, message}]
function setMarkers(view, markers) {
  const doc = view.state.doc;
  const diags = [];
  for (const m of markers) {
    if (m.line < 1 || m.line > doc.lines) continue;
    const line = doc.line(m.line);
    diags.push({ from: line.from, to: line.to, severity: m.severity || "error",
                 message: m.message || "" });
  }
  view.dispatch(setDiagnostics(view.state, diags));
}

// the identifier a declarator declares, or null if it declares nothing
// (or declares a function, i.e. it is a prototype)
const DECLARATORS = new Set(["InitDeclarator", "PointerDeclarator", "ArrayDeclarator",
  "ParenthesizedDeclarator", "ReferenceDeclarator"]);
function declaratorName(node, typedef) {
  for (let depth = 0; node && depth < 20; depth++) {
    const n = node.name;
    if (n === "Identifier" || (typedef && n === "TypeIdentifier")) return node;
    if (n === "FunctionDeclarator") {
      // f(int) is a prototype; (*f)(int) is a pointer to a function
      const inner = node.firstChild;
      if (!inner || inner.name !== "ParenthesizedDeclarator") return null;
      node = inner;
      continue;
    }
    if (!DECLARATORS.has(n)) return null;
    let next = null;
    for (let c = node.firstChild; c; c = c.nextSibling) {
      if (c.name === "Identifier" || c.name === "TypeIdentifier" || c.name === "FunctionDeclarator" ||
          DECLARATORS.has(c.name)) { next = c; break; }
    }
    node = next;
  }
  return null;
}

// functions and other symbols, for the sidebar
function symbols(state, lang) {
  const out = [];
  const doc = state.doc;
  if (lang === "c") {
    const tree = ensureSyntaxTree(state, state.doc.length, 200) || syntaxTree(state);
    tree.iterate({
      enter(node) {
        const t = node.name;
        if (t === "FunctionDefinition") {
          const decl = node.node.getChild("FunctionDeclarator");
          const id = decl && (decl.getChild("Identifier") || decl.firstChild);
          if (id) out.push({ kind: "function", name: doc.sliceString(id.from, id.to),
                             line: doc.lineAt(node.from).number });
          return false;
        }
        if (t === "StructSpecifier" || t === "UnionSpecifier" || t === "EnumSpecifier") {
          const id = node.node.getChild("TypeIdentifier");
          if (id && node.node.getChild("FieldDeclarationList", null) ||
              id && node.node.getChild("EnumeratorList", null)) {
            out.push({ kind: t.replace("Specifier", "").toLowerCase(),
                       name: doc.sliceString(id.from, id.to),
                       line: doc.lineAt(node.from).number });
          }
        }
        if (t === "PreprocDirective") {
          // #define NAME ... or #define NAME(args) ...
          const first = node.node.firstChild;
          const id = node.node.getChild("Identifier");
          if (first && first.name === "#define" && id) {
            out.push({ kind: "macro", name: doc.sliceString(id.from, id.to),
                       line: doc.lineAt(node.from).number });
          }
          return false;
        }
        if (t === "Declaration" || t === "TypeDefinition") {
          // variables (and typedefs) declared outside any function.
          // Function prototypes are left out, as Geany does.
          const kind = t === "TypeDefinition" ? "typedef"
            : node.node.getChild("extern") ? "extern" : "variable";
          const line = doc.lineAt(node.from).number;
          let sawType = false;
          for (let c = node.node.firstChild; c; c = c.nextSibling) {
            // the first type name is the base type, not a declared name
            if (!sawType && /^(PrimitiveType|SizedTypeSpecifier|TypeIdentifier|ScopedTypeIdentifier|StructSpecifier|UnionSpecifier|EnumSpecifier)$/.test(c.name)) {
              sawType = true;
              continue;
            }
            const id = declaratorName(c, kind === "typedef");
            if (id) out.push({ kind, name: doc.sliceString(id.from, id.to), line });
          }
          // a struct, union or enum defined inside the declaration
          return undefined;
        }
        return undefined;
      },
    });
  } else if (lang === "pasm") {
    for (let i = 1; i <= doc.lines; i++) {
      const text = doc.line(i).text;
      const m = text.match(/^([A-Za-z_][A-Za-z0-9_]*)\b/);
      if (m && !/^(if_|org|long|word|byte|res|con|dat|var|pub|pri|obj)/i.test(m[1])) {
        out.push({ kind: "label", name: m[1], line: i });
      }
    }
  } else if (lang === "lua") {
    for (let i = 1; i <= doc.lines; i++) {
      const m = doc.line(i).text.match(/^\s*(?:local\s+)?function\s+([\w.:]+)/);
      if (m) out.push({ kind: "function", name: m[1], line: i });
    }
  }
  return out;
}

// find the next (or previous) match of text from the cursor, wrapping
// around the document, as Geany's toolbar search box does. Returns true
// if a match was found.
function findText(view, text, backwards) {
  if (!text) return false;
  const state = view.state;
  const lower = text === text.toLowerCase();    // smart case
  const norm = lower ? (s) => s.toLowerCase() : undefined;
  const sel = state.selection.main;
  const matches = [];
  const cursor = new SearchCursor(state.doc, text, 0, state.doc.length, norm);
  while (!cursor.next().done) {
    matches.push({ from: cursor.value.from, to: cursor.value.to });
    if (matches.length > 100000) break;
  }
  if (!matches.length) return false;
  let m;
  if (backwards) {
    m = [...matches].reverse().find((x) => x.from < sel.from) || matches[matches.length - 1];
  } else {
    m = matches.find((x) => x.from > sel.from || (x.from === sel.from && sel.empty)) || matches[0];
  }
  view.dispatch({
    selection: { anchor: m.from, head: m.to },
    effects: EditorView.scrollIntoView(m.from, { y: "center" }),
  });
  return true;
}

window.CatalinaEditor = {
  findText,
  languages,
  languageFor,
  createState,
  createView,
  defaultSettings,
  applySettings,
  reconfigure,
  cursorInfo,
  gotoLine: gotoLineNumber,
  promptGotoLine: gotoLine,
  openSearch: openSearchPanel,
  setMarkers,
  symbols,
  undo,
  redo,
  EditorView,
};
