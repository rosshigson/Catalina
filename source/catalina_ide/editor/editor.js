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
  rectangularSelection, crosshairCursor, dropCursor,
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
  gotoLine,
} from "@codemirror/search";
import { lintGutter, setDiagnostics } from "@codemirror/lint";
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

const theme = EditorView.theme({
  "&": { height: "100%", fontSize: "13px" },
  ".cm-scroller": { fontFamily: "Consolas, 'DejaVu Sans Mono', Menlo, monospace" },
  ".cm-gutters": { backgroundColor: "#f4f4f4", borderRight: "1px solid #ddd" },
});

function createState(doc, lang, opts = {}) {
  const language = languages[lang] || languages.text;
  return EditorState.create({
    doc,
    extensions: [
      lineNumbers(),
      highlightActiveLineGutter(),
      highlightSpecialChars(),
      history(),
      foldGutter(),
      lintGutter(),
      drawSelection(),
      dropCursor(),
      EditorState.allowMultipleSelections.of(true),
      indentOnInput(),
      syntaxHighlighting(defaultHighlightStyle, { fallback: true }),
      bracketMatching(),
      rectangularSelection(),
      crosshairCursor(),
      highlightActiveLine(),
      highlightSelectionMatches(),
      search({ top: true }),
      EditorState.tabSize.of(opts.tabSize || 8),
      indentUnit.of(" ".repeat(opts.indentWidth || 4)),
      keymap.of([
        ...defaultKeymap, ...searchKeymap, ...historyKeymap, ...foldKeymap,
        indentWithTab,
      ]),
      theme,
      language.make(),
      opts.extensions || [],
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
        if (t === "PreprocDirective" || t === "PreprocDefine" ||
            t === "PreprocFunctionDef") {
          const id = node.node.getChild("Identifier");
          if (id && (t === "PreprocDefine" || t === "PreprocFunctionDef")) {
            out.push({ kind: "macro", name: doc.sliceString(id.from, id.to),
                       line: doc.lineAt(node.from).number });
          }
          return false;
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

window.CatalinaEditor = {
  languages,
  languageFor,
  createState,
  createView,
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
