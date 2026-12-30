#!/usr/bin/env python3
"""Zero-dependency architecture boundary check for Python and Dart/Flutter projects.

Usage:  python3 check_boundaries.py [path/to/architecture-rules.json]
Config: see references/enforcement.md (same format as check-boundaries.mjs). Dart is used when the
config says "language": "dart", or when the root has a pubspec.yaml and the config names no language.
Exit code 1 on violations, so it can run in tests/CI.

Parts (optional): "parts": {"<module>": {"<part>": ["<part it may use>", ...]}} splits one module into
folders lib/features/<module>/<part>/ with their own layers. Another part is reached only through its
entry "<part>/<part>.dart" ("partEntry"; it must not export the part's private layers) or, from a
private layer (data/) only, its data entry "<part>/<part>_data.dart" ("partDataEntry"; exports only
that layer). Files of the module outside a part, other than its public entry, are an error, and so are
part cycles. "partDiagrams": {"<module>": "<file or folder>"} compares a Mermaid block marked
"%% arch:level-2 <module>" with the part graph, as the level-1 diagram is compared with the modules.
A part may also have a model entry "<part>/<part>_model.dart" ("partModelEntry"): it exports only the
part's domain/ files, so other parts' domain code can use the part's model without its widgets.

Outside the modules (Dart): a file under lib/ that lies in no module and no "shared" path (the
composition root, lib/app/…) may import a module only through its public entry "<module>/<module>.dart".
"harness": ["tool", ...] names folders of harness code (labs, benches, pack builders; never shipped):
their files may import module internals, are exempt from every module rule, and the checker prints how
many such imports they hold ("harness tool: N imports of module internals in M files"), never a violation.

Domain purity of the import closure: a domain/ file must not reach a "domainForbidden" library through
any chain of imports inside the project either (a barrel that also exports widgets, a part entry, …).
The chain follows `show` lists: importing `x.dart show A` follows only those of x.dart's exports that
can carry A (an export with a `show` list naming A, or one without a list), and every import of a file
it reaches. So a domain file may use a barrel's pure names by naming them; an import without `show`
follows everything the barrel exports.

Store-only code (optional): "storeEntry": "{module}_store.dart" is a module's second entry, for the store
builds only, and "storeWiring": "lib/app/store_wiring.dart" the one file that may import it (the F-Droid build never
reaches that file). "storeParts": {"<module>": ["<part>", ...]} names parts reached only through that entry: no other
part (and not the public entry) may import them, except another store-only part along its declared part dependency
(plan subscription: `purchases` → `kritzel_ai`, both behind the store entry), and nothing inside the module imports
the store entry.

Size marks (optional; review "Lights & stage" H8): "sizeMarks": {"skip": [<glob>, ...], "marks": {"<path>": <lines>}}
names files and folders (from the root) with the size the owner set for them. A folder's size is the sum over its
source files of the config's language below it (*.dart, or *.py), without the files matching a "skip" glob (fnmatch
against the path from the root, e.g. "*.g.dart"); a size is a file's count of newline characters, as `wc -l` counts.
After the violations the checker prints one line per mark past it, largest share first ("PAST MARK <path>: 13,120
lines (mark 13,000)"), then "size marks: N checked, M past". A past mark is a warning and leaves the exit code as it
is; a mark whose path doesn't exist is a violation ("size mark path not found: <path>"), so a rename or a cut updates
its marks in the same change. Without the key nothing is printed.

Foundation modules (optional; ADR-0031): "foundationModules": ["<module>", ...] names modules at the bottom that
many modules may use (the look, `themes`). The level-1 diagram must show each as a block, but arrows into it need not
be drawn (one note says who uses it); "allowedDependencies" still lists it for every module that may use it, and every
other rule applies to it as to any module. An arrow into it that is drawn is still checked against the rules.

Module model entries (optional; ADR-0040): "moduleModelEntry": "{module}_model.dart" is a module's second entry
beside its public entry: the model and ports, for other modules (and second composition roots) that need the model
but not the module's widgets. Other modules and the code outside the modules may import it instead of the public
entry. It must be **pure by its compile closure**: every import, export and part of every file it reaches is followed
whatever `show` or `hide` says (that is what the compiler loads), and the closure may hold no "domainForbidden"
library, no presentation/ file and no data/ file, except a reader the config names in "modelEntryReaders":
{"<module>": ["<path from the module folder>", ...]} together with the data/ files beside it that it reaches. Neither
the module's own parts nor its public entry import it.

Root entries (optional; ADR-0040): "rootEntries": {"<module>": ["<file>", ...]} names further files at the top of a
module that only code outside the modules (composition roots, lib/app, harness code) may import, never a module, the
module's own parts included (the theater's stage entry `theater_stage.dart` for a second composition root).

Closure report (plan module-model-entries, until the next step makes it the rule):
`python3 check_boundaries.py --closure-report [config]` prints, for every domain/ file, part model entry and module
model entry whose compile closure (every import, export and part, whatever `show` or `hide` says) holds a
"domainForbidden" library, a presentation/ file or a data/ file other than a named reader ("modelEntryReaders", any
module's) and the data/ files beside it, one line "<file>: <shortest chain>", then a count; it exits 0.

Self-test:  python3 check_boundaries.py --self-test
"""
import fnmatch
import ast
import json
import re
import sys
from pathlib import Path

SKIP_DIRS = {"tests", "__pycache__", ".venv", "venv", "build", "dist"}
DART_SKIP_DIRS = {"test", "integration_test", "test_driver", ".dart_tool", "build", "android", "ios", "macos",
                  "linux", "windows", "web", ".fvm", ".pub-cache"}
DART_DIRECTIVE = re.compile(r"^[ \t]*(import|export|part)[ \t]+(?!of\b)((?:['\"][^'\"]+['\"][^;]*?)+);", re.M | re.S)
DART_URI = re.compile(r"['\"]([^'\"]+)['\"]")


DART_SHOW = re.compile(r"\bshow\b(.*?)(?:\bhide\b|$)", re.S)


class DartDirective:
    """One import/export/part URI in a Dart file (conditional imports yield one per URI). [show] is
    the frozenset of names of its `show` list, or None (no list: everything)."""
    def __init__(self, kind, uri, lineno, show=None):
        self.kind, self.uri, self.lineno, self.show = kind, uri, lineno, show


def show_names(text):
    """The names of a directive's `show` list (frozenset), or None if it has none."""
    rest = DART_URI.sub(" ", text)
    m = DART_SHOW.search(rest)
    if not m:
        return None
    return frozenset(n for n in re.split(r"[\s,]+", m.group(1)) if n)


def find_cycles(graph):
    cycles, state, stack = [], {}, []

    def visit(n):
        state[n] = 1
        stack.append(n)
        for m in sorted(graph.get(n, ())):
            if state.get(m) == 1:
                cycles.append(stack[stack.index(m):] + [m])
            elif not state.get(m):
                visit(m)
        stack.pop()
        state[n] = 2

    for n in sorted(graph):
        if not state.get(n):
            visit(n)
    return cycles


def exported_names(tree):
    """Names listed in __all__, or None if the module doesn't define it."""
    for node in tree.body:
        if isinstance(node, ast.Assign) and any(getattr(t, "id", None) == "__all__" for t in node.targets):
            try:
                return set(ast.literal_eval(node.value))
            except ValueError:
                return None
    return None


# --- optional: level-1 diagram vs. code ------------------------------------
NODE = re.compile(r'^([A-Za-z_][\w-]*)\s*(?:\[\[|\[\(|\(\[|\(\(|\[|\(|\{\{|\{|>)\s*"?`?([^\]\)\}"`]*)')
ARROW = re.compile(r'\s*(-->|---|-\.->|==>|-\.-)\s*')
SKIP_LINE = re.compile(r'^(flowchart|graph|subgraph|end\b|classDef|class |style |direction|linkStyle|click )')


def level1_diagram(target, marker=r"arch:level-1\b"):
    files = sorted(p for p in target.rglob("*.md") if not SKIP_DIRS & set(p.parts)) if target.is_dir() else [target]
    for f in files:
        for body in re.findall(r"```mermaid\n(.*?)```", f.read_text(errors="ignore"), re.S):
            if re.search(r"^\s*%%\s*" + marker, body, re.M):
                return f, body
    return None


def parse_diagram(body):
    labels, edges = {}, []

    def note(tok):
        t = re.sub(r":::\w+$", "", tok.strip())
        m = NODE.match(t)
        idm = m.group(1) if m else (re.match(r"^[A-Za-z_][\w-]*", t) or [None])[0]
        if not idm:
            return None
        names = labels.setdefault(idm, {idm.lower()})
        if m and m.group(2):
            names.add(m.group(2).strip().rstrip("/").lower())
        return idm

    for line in body.splitlines():
        line = line.strip()
        if not line or line.startswith("%%") or SKIP_LINE.match(line):
            continue
        flat = re.sub(r"(-->|---|-\.->|==>|-\.-)\|[^|]*\|", r"\1", line)
        flat = re.sub(r'--\s*"[^"]*"\s*-->', "-->", flat)
        flat = re.sub(r'--\s+[^->"]+?\s+-->', "-->", flat)
        flat = re.sub(r'-\.\s*"[^"]*"\s*\.->', "-.->", flat)
        flat = re.sub(r'-\.\s+[^.>"]+?\s+\.->', "-.->", flat)
        flat = re.sub(r'==\s*"[^"]*"\s*==>', "==>", flat)
        parts = ARROW.split(flat)
        if len(parts) == 1:
            note(parts[0])
            continue
        for i in range(0, len(parts) - 2, 2):
            a, b = note(parts[i]), note(parts[i + 2])
            if a and b:
                edges.append((a, b, "." in parts[i + 1]))
    return labels, edges


class Checker:
    def __init__(self, cfg_path):
        cfg = json.loads(Path(cfg_path).read_text())
        self.cfg = cfg
        self.root = (Path(cfg_path).resolve().parent / cfg.get("root", ".")).resolve()
        self.mroot = Path(cfg["modulesRoot"]).parts
        self.nested = cfg.get("nested", False)
        lang = cfg.get("language") or ("dart" if (self.root / "pubspec.yaml").exists() else "python")
        self.lang = lang
        self.package = None
        if lang == "dart":
            m = re.search(r"^name:\s*([\w]+)", (self.root / "pubspec.yaml").read_text(), re.M) if (self.root / "pubspec.yaml").exists() else None
            self.package = cfg.get("package") or (m.group(1) if m else None)
        # Dart's convention is a barrel file named after the folder: lib/features/story/story.dart
        self.entries = cfg.get("publicEntry", ["{module}.dart"] if lang == "dart" else ["__init__.py"])
        self.layers = cfg.get("layers", ["domain", "application", "adapters"])  # inner -> outer; [] = boundaries only
        self.inner = self.layers[0] if self.layers else None
        self.outer = self.layers[-1] if self.layers else None
        self.private = set(cfg.get("privateLayers", self.layers[-1:]))  # a public entry must not re-export these
        self.forbidden = [re.compile(p) for p in cfg.get("domainForbidden", [])]
        self.allowed = cfg.get("allowedDependencies")
        self.shared = [dict(s, parts=Path(s["path"]).parts) for s in cfg.get("shared", [])]
        self.comp_roots = {Path(c).as_posix() for c in cfg.get("compositionRoots", [])}
        # harness code (tool/): internals allowed, counted ({path: [imports, files]})
        self.harness = [Path(h).parts for h in cfg.get("harness", [])]
        self.harness_counts = {Path(h).as_posix(): [0, 0] for h in cfg.get("harness", [])}
        self.store_entry = cfg.get("storeEntry")
        self.store_wiring = cfg.get("storeWiring")
        self.store_parts = {k: set(v) for k, v in cfg.get("storeParts", {}).items()}
        self.module_model_entry = cfg.get("moduleModelEntry")
        self.model_readers = {k: [Path(r).parts for r in v] for k, v in cfg.get("modelEntryReaders", {}).items()}
        self.root_entries = {k: set(v) for k, v in cfg.get("rootEntries", {}).items()}
        w = cfg.get("wiringEntry")
        self.wiring = w.rsplit(".", 1)[0] if w else None
        # parts: {module key: {part: [parts it may use]}}
        self.parts = cfg.get("parts", {})
        self.part_entry = cfg.get("partEntry", "{part}.dart")
        self.part_data_entry = cfg.get("partDataEntry", "{part}_data.dart")
        self.part_model_entry = cfg.get("partModelEntry", "{part}_model.dart")
        self._directives = {}
        self._closure = {}
        self.closure_report = []  # [(file, chain)] for --closure-report
        self.part_diagrams = cfg.get("partDiagrams", {})
        self.size_marks = cfg.get("sizeMarks")
        self.past_marks = []  # [(path, lines, mark)], largest share first
        self.violations = []
        self.group_graph, self.module_graph = {}, {}
        self.part_graph = {key: {} for key in self.parts}

    # --- locating files -------------------------------------------------
    def locate(self, rel_parts):
        """{group, module, key, rest} for a path relative to root, or None outside modulesRoot."""
        n = len(self.mroot)
        if tuple(rel_parts[:n]) != tuple(self.mroot) or self.shared_of(rel_parts):
            return None  # outside modulesRoot, or shared code living inside it
        parts = list(rel_parts[n:])
        if not self.nested:
            return dict(group=None, module=parts[0], key=parts[0], rest=parts[1:]) if len(parts) > 1 else None
        if len(parts) < 2:
            return None
        if len(parts) == 2:  # group-level file, e.g. the group facade
            return dict(group=parts[0], module=None, key=parts[0], rest=parts[1:])
        return dict(group=parts[0], module=parts[1], key=f"{parts[0]}/{parts[1]}", rest=parts[2:])

    def layer_of(self, loc):
        if not loc or not loc["module"]:
            return None
        return next((l for l in self.layers if l in loc["rest"][:-1]), None)

    def is_entry(self, name, folder=None):
        return any(name == e.replace("{module}", folder or "") if "{module}" in e else name == e for e in self.entries)

    def is_store_entry(self, name, module):
        return bool(self.store_entry) and name == self.store_entry.replace("{module}", module or "")

    def is_model_entry(self, name, module):
        return bool(self.module_model_entry) and name == self.module_model_entry.replace("{module}", module or "")

    def is_root_entry(self, name, module):
        return name in self.root_entries.get(module, ())

    def model_entry_problems(self, f, module):
        """For a module model entry: [(file or library, chain)] of what its compile closure must not hold
        (see the module docstring), each with the shortest chain of project files from [f] to it."""
        readers = {Path(*self.mroot, module, *r) for r in self.model_readers.get(module, [])}
        return self.closure_problems(f, readers)

    def all_readers(self):
        """Every named pure reader ("modelEntryReaders") of every module, as paths from the root."""
        return {Path(*self.mroot, m, *r) for m, rs in self.model_readers.items() for r in rs}

    def closure_problems(self, f, readers, first=False):
        """[(file or library, chain)] of what [f]'s compile closure inside lib/ must not hold: a
        "domainForbidden" library, a presentation/ file, or a file in a private layer (data/) other
        than one of [readers] and the private files beside a reader that the reader reaches. Every
        import, export and part is followed, whatever `show` or `hide` says (what the compiler
        loads), and every URI of a conditional import. Breadth first, so each chain is the shortest
        from [f]; with [first], stops at the first problem."""
        problems, seen = [], {f.relative_to(self.root)}
        queue = [(f, [], False)]
        while queue:
            path, chain, via_reader = queue.pop(0)
            for d in self.dart_directives(path):
                target, raw = self.resolve_dart(path, d)
                if target is None:
                    if any(p.search(raw) for p in self.forbidden) and raw not in seen:
                        seen.add(raw)
                        problems.append((raw, chain + [path.relative_to(self.root).as_posix()]))
                        if first:
                            return problems
                    continue
                if target.suffix != ".dart" or target.parts[0] != "lib" or target in seen:
                    continue
                seen.add(target)
                nxt_chain = chain + [path.relative_to(self.root).as_posix()]
                loc = self.locate(target.parts)
                layer = self.layer_of(loc)
                reader = target in readers
                beside = via_reader and any(target.parent == r.parent for r in readers)
                if layer == "presentation" or (layer in self.private and not reader and not beside):
                    problems.append((target.as_posix(), nxt_chain))
                    if first:
                        return problems
                    continue
                queue.append((self.root / target, nxt_chain, via_reader or reader))
        return problems

    def closure_chain(self, f):
        """For a domain/ file or a model entry: the shortest chain from [f] to what its compile
        closure must not hold (see closure_problems, with every named reader allowed), as
        [f, ..., file or library]; or None. Memoized per file."""
        if f not in self._closure:
            found = self.closure_problems(f, self.all_readers(), first=True)
            self._closure[f] = found[0][1] + [found[0][0]] if found else None
        return self._closure[f]

    def is_wiring(self, name):
        return self.wiring is not None and name.rsplit(".", 1)[0] == self.wiring

    def part_of(self, loc):
        """The part a module file belongs to, or None (no parts, the module entry, a stray file)."""
        parts = self.parts.get(loc["key"]) if loc and loc["module"] else None
        rest = loc["rest"] if parts else []
        return rest[0] if len(rest) > 1 and rest[0] in parts else None

    def part_entry_kind(self, loc, part):
        """'main', 'model' or 'data' if loc is that part's entry, model entry or data entry, else None."""
        rest = loc["rest"]
        if len(rest) != 2 or rest[0] != part:
            return None
        if rest[1] == self.part_entry.replace("{part}", part):
            return "main"
        if rest[1] == self.part_model_entry.replace("{part}", part):
            return "model"
        if rest[1] == self.part_data_entry.replace("{part}", part):
            return "data"
        return None

    def harness_of(self, rel_parts):
        """The harness path (posix) [rel_parts] lies under, or None."""
        h = next((h for h in self.harness if tuple(rel_parts[:len(h)]) == h), None)
        return Path(*h).as_posix() if h else None

    def shared_of(self, rel_parts):
        return next((s for s in self.shared if tuple(rel_parts[:len(s["parts"])]) == s["parts"]), None)

    # --- import resolution ----------------------------------------------
    def resolve(self, src_file, node):
        """[(target path relative to root or None, raw name)] for an import node."""
        results = []
        if isinstance(node, ast.Import):
            results = [(a.name, a.name) for a in node.names]
        elif isinstance(node, ast.ImportFrom):
            base = node.module or ""
            if node.level:
                pkg = src_file.parent
                for _ in range(node.level - 1):
                    pkg = pkg.parent
                dotted = ".".join(list(pkg.relative_to(self.root).parts) + ([base] if base else []))
            else:
                dotted = base
            results.append((dotted, ("." * node.level) + base))
            for a in node.names:  # `from pkg import sub` may import a submodule
                results.append((f"{dotted}.{a.name}" if dotted else a.name, None))
        out = []
        for dotted, raw in results:
            p = self.root.joinpath(*dotted.split("."))
            if p.with_suffix(".py").exists():
                out.append((p.with_suffix(".py").relative_to(self.root), raw or dotted))
            elif (p / "__init__.py").exists():
                out.append(((p / "__init__.py").relative_to(self.root), raw or dotted))
            elif raw is not None:
                out.append((None, raw))
        return out

    def dart_directives(self, f):
        if f in self._directives:
            return self._directives[f]
        text = f.read_text(errors="ignore")
        code = re.sub(r"/\*.*?\*/", lambda m: re.sub(r"[^\n]", " ", m.group(0)), text, flags=re.S)
        code = re.sub(r"//[^\n]*", "", code)
        out = []
        for m in DART_DIRECTIVE.finditer(code):
            line = code.count("\n", 0, m.start(2)) + 1
            show = show_names(m.group(2))
            out += [DartDirective(m.group(1), u, line, show) for u in DART_URI.findall(m.group(2))]
        self._directives[f] = out
        return out

    def forbidden_chain(self, f):
        """For a domain file: the shortest chain of project files (with `show` lists followed) from
        [f] to a forbidden library it reaches only indirectly, as [file, ..., library]; or None."""
        start = (f, None)
        seen, queue = {start}, [(f, None, [])]
        while queue:
            path, names, chain = queue.pop(0)
            for d in self.dart_directives(path):
                if d.kind == "export":
                    want = d.show if names is None else (names if d.show is None else names & d.show)
                    if names is not None and not want:
                        continue
                elif d.kind == "part":
                    want = None
                else:
                    want = d.show
                target, raw = self.resolve_dart(path, d)
                if target is None:
                    if chain and any(p.search(raw) for p in self.forbidden):
                        return chain + [raw]
                    continue
                nxt = self.root / target
                if nxt.suffix != ".dart" or "lib" != target.parts[0]:
                    continue
                key = (nxt, want)
                if key not in seen:
                    seen.add(key)
                    queue.append((nxt, want, chain + [target.as_posix()]))
        return None

    def resolve_dart(self, src_file, d):
        """(target path relative to root or None, raw uri) for a Dart directive."""
        uri = d.uri
        own = f"package:{self.package}/" if self.package else None
        if own and uri.startswith(own):
            p = self.root / "lib" / uri[len(own):]
        elif ":" in uri.split("/")[0]:  # dart:, package: of another package, http:
            return (None, uri)
        else:
            p = (src_file.parent / uri).resolve()
        try:
            return (p.relative_to(self.root), uri) if p.exists() else (None, uri)
        except ValueError:
            return (None, uri)

    # --- rules ------------------------------------------------------------
    def report(self, where, msg):
        self.violations.append(f"{where}: {msg}")

    def check_allowed(self, where, level, frm, to):
        if self.allowed is not None and to not in self.allowed.get(frm, []):
            self.report(where, f"{level} dependency {frm} -> {to} not in allowedDependencies")

    def check_file(self, f):
        rel = f.relative_to(self.root)
        src = self.locate(rel.parts)
        src_layer = self.layer_of(src)
        src_module_entry = bool(src and src["module"] and len(src["rest"]) == 1 and self.is_entry(src["rest"][0], src["module"]))
        src_group_facade = bool(self.nested and src and not src["module"] and self.is_entry(src["rest"][0], src["group"]))
        src_shared = self.shared_of(rel.parts)
        comp = rel.as_posix() in self.comp_roots
        if self.lang == "dart" and self.harness_of(rel.parts):
            self.count_harness(f, rel)
            return
        # Dart code under lib/ outside the modules and the shared folders (the composition root)
        outside = bool(self.lang == "dart" and not src and not src_shared and rel.parts[:1] == ("lib",))
        if src and src["module"]:
            self.module_graph.setdefault(src["key"], set())
            self.check_part_file(rel, src)
        if self.nested and src:
            self.group_graph.setdefault(src["group"], set())
        if self.lang == "dart":
            items = [(d, [self.resolve_dart(f, d)]) for d in self.dart_directives(f)]
            exports = None
        else:
            try:
                tree = ast.parse(f.read_text(), str(f))
            except SyntaxError as e:
                self.report(rel, f"cannot parse ({e.msg})")
                return
            exports = exported_names(tree) if src_module_entry else None
            items = [(n, self.resolve(f, n)) for n in ast.walk(tree) if isinstance(n, (ast.Import, ast.ImportFrom))]

        for node, targets in items:
            for target, raw in targets:
                where = f"{rel}:{node.lineno}"
                if target is None:  # external import
                    if src_layer and src_layer == self.inner and any(p.search(raw) for p in self.forbidden):
                        self.report(where, f"{self.inner}/ imports technical library '{raw}'")
                    continue
                tgt = self.locate(target.parts)
                tgt_shared = self.shared_of(target.parts)
                if src_shared and not src_shared.get("mayImportModules") and tgt:
                    self.report(where, f"shared code ({src_shared['path']}) imports '{tgt['key']}'")
                if src_layer and src_layer == self.inner and tgt_shared and not tgt_shared.get("domainMayImport"):
                    self.report(where, f"{self.inner}/ imports shared technical code ({tgt_shared['path']}); pass it in through a port")
                if outside and tgt and tgt["module"]:
                    rest = tgt["rest"]
                    if len(rest) == 1 and self.is_store_entry(rest[0], tgt["module"]):
                        if rel.as_posix() != self.store_wiring:
                            self.report(where, f"only {self.store_wiring} may import {tgt['key']}'s store entry {rest[0]}")
                    elif not (len(rest) == 1 and (self.is_entry(rest[0], tgt["module"])
                                                  or self.is_model_entry(rest[0], tgt["module"])
                                                  or self.is_root_entry(rest[0], tgt["module"]))):
                        self.report(where, f"outside the modules, imports {tgt['key']}'s internal "
                                           f"{'/'.join(rest)}; use {tgt['module']}.dart")
                if not src or not tgt:
                    continue
                self.check_edge(where, node, src, tgt, src_layer, src_module_entry, src_group_facade, exports, comp)
        if (self.lang == "dart" and src and src["module"] and len(src["rest"]) == 1
                and self.is_model_entry(src["rest"][0], src["module"])):
            for what, chain in self.model_entry_problems(f, src["module"]):
                self.report(rel, f"model entry's compile closure holds '{what}' (through {' -> '.join(chain)}); "
                                 f"it exports only files whose whole closure is pure")
        if self.lang == "dart" and src and src["module"] and (
                (src_layer and src_layer == self.inner)
                or (len(src["rest"]) == 1 and self.is_model_entry(src["rest"][0], src["module"]))
                or (self.part_of(src) and self.part_entry_kind(src, self.part_of(src)) == "model")):
            chain = self.closure_chain(f)
            if chain:
                self.closure_report.append((rel.as_posix(), chain))
        if self.lang == "dart" and src_layer and src_layer == self.inner and self.forbidden:
            chain = self.forbidden_chain(f)
            if chain:
                self.report(rel, f"{self.inner}/ reaches technical library '{chain[-1]}' through "
                                 f"{' -> '.join(chain[:-1])}; import pure files or name what it uses (show)")

    def count_harness(self, f, rel):
        """Counts [f]'s imports of module internals for its harness path; no rule applies to it."""
        n = 0
        for d in self.dart_directives(f):
            target, _ = self.resolve_dart(f, d)
            tgt = self.locate(target.parts) if target is not None else None
            if tgt and tgt["module"] and not (len(tgt["rest"]) == 1 and self.is_entry(tgt["rest"][0], tgt["module"])):
                n += 1
        if n:
            counts = self.harness_counts[self.harness_of(rel.parts)]
            counts[0] += n
            counts[1] += 1

    def check_edge(self, where, node, src, tgt, src_layer, src_module_entry, src_group_facade, exports, comp):
        rest = tgt["rest"]
        single = len(rest) == 1
        if self.nested and src["group"] != tgt["group"]:
            self.group_graph.setdefault(src["group"], set()).add(tgt["group"])
            facade = not tgt["module"] and single and self.is_entry(rest[0], tgt["group"])
            wiring = not tgt["module"] and single and self.is_wiring(rest[0])
            if wiring and not comp:
                self.report(where, f"only composition roots may import {tgt['group']}/{self.cfg['wiringEntry']}")
            elif not facade and not wiring:
                inner = "/".join(([tgt["module"]] if tgt["module"] else []) + rest)
                self.report(where, f"imports inside group '{tgt['group']}' ({inner}); use the group facade")
            self.check_allowed(where, "group", src["group"], tgt["group"])
            return
        if tgt["module"] and src["module"] != tgt["module"]:
            if src["module"]:
                self.module_graph.setdefault(src["key"], set()).add(tgt["key"])
                self.check_allowed(where, "module", src["key"], tgt["module"] if self.nested else tgt["key"])
            entry = single and (self.is_entry(rest[0], tgt["module"]) or self.is_model_entry(rest[0], tgt["module"]))
            wiring = single and self.is_wiring(rest[0])
            if single and self.is_root_entry(rest[0], tgt["module"]):
                self.report(where, f"imports {tgt['key']}/{rest[0]}, which only code outside the modules may import; "
                                   f"use {tgt['module']}.dart")
            elif wiring and not comp:
                self.report(where, f"only composition roots may import {tgt['key']}/{self.cfg['wiringEntry']}")
            elif not entry and not wiring:
                who = "group facade exposes" if src_group_facade else "imports"
                self.report(where, f"{who} internals of '{tgt['key']}' ({'/'.join(rest)}); use its public entry")
            return
        if self.nested and src["module"] and not tgt["module"]:
            self.report(where, f"module imports its own group's '{'/'.join(rest)}'; import the sibling module's entry instead")
            return
        if src["module"] and src["module"] == tgt["module"]:
            if len(rest) == 1 and (self.is_root_entry(rest[0], tgt["module"])
                                   or self.is_model_entry(rest[0], tgt["module"])):
                self.report(where, f"imports its own module's entry {rest[0]}; inside '{tgt['key']}' use the part entries")
            if len(rest) == 1 and self.is_store_entry(rest[0], tgt["module"]):
                self.report(where, f"imports the store entry {rest[0]} inside '{tgt['key']}'; "
                                   f"only {self.store_wiring} may import it")
            tp = self.part_of(tgt)
            store_parts = self.store_parts.get(tgt["key"], set())
            if (tp in store_parts and self.part_of(src) not in store_parts
                    and not (len(src["rest"]) == 1 and self.is_store_entry(src["rest"][0], src["module"]))):
                self.report(where, f"store-only part '{tp}' is reached only through the store entry "
                                   f"{self.store_entry.replace('{module}', tgt['module'])}")
            tgt_layer = self.layer_of(tgt)
            if src["key"] in self.parts:
                self.check_part_edge(where, node, src, tgt, src_layer, tgt_layer)
            if src_layer and tgt_layer and self.layers.index(tgt_layer) > self.layers.index(src_layer):
                self.report(where, f"{src_layer}/ imports outer layer {tgt_layer}/")
            # importing adapters to wire them is fine; re-exporting them (__all__, Dart `export`) is not
            if self.lang == "dart":
                if src_module_entry and tgt_layer in self.private and node.kind == "export":
                    self.report(where, f"public entry exports adapter file {'/'.join(rest)}; keep adapters private")
            elif src_module_entry and tgt_layer in self.private and exports and isinstance(node, ast.ImportFrom):
                leaked = sorted(exports & {a.asname or a.name for a in node.names})
                if leaked:
                    self.report(where, f"public entry exports adapter(s) {leaked}; keep adapters private")

    # --- parts inside a module ------------------------------------------
    def check_part_file(self, rel, src):
        parts = self.parts.get(src["key"])
        if not parts:
            return
        rest = src["rest"]
        if len(rest) == 1 and (self.is_entry(rest[0], src["module"]) or self.is_store_entry(rest[0], src["module"])
                               or self.is_model_entry(rest[0], src["module"])
                               or self.is_root_entry(rest[0], src["module"])):
            return
        part = self.part_of(src)
        if part is None:
            self.report(rel, f"file outside the parts of '{src['key']}' ({', '.join(sorted(parts))}); "
                             f"only its public entry sits at the top")
            return
        self.part_graph[src["key"]].setdefault(part, set())
        if len(rest) == 2 and not self.part_entry_kind(src, part):
            self.report(rel, f"file directly in part '{part}'; put it in a layer folder "
                             f"({', '.join(self.layers)}) or make it the part's entry")

    def check_part_edge(self, where, node, src, tgt, src_layer, tgt_layer):
        key, parts = src["key"], self.parts[src["key"]]
        sp, tp = self.part_of(src), self.part_of(tgt)
        if tp is None:
            if sp and len(tgt["rest"]) == 1 and self.is_entry(tgt["rest"][0], tgt["module"]):
                self.report(where, f"part '{sp}' imports its own module's public entry; use the part entries")
            return
        if sp is None:  # the module's public entry: the layer rules below still apply
            return
        src_entry = self.part_entry_kind(src, sp)
        if sp == tp:
            if src_entry == "main" and tgt_layer in self.private and node.kind == "export":
                self.report(where, f"entry of part '{sp}' exports {tgt_layer}/ file "
                                   f"{'/'.join(tgt['rest'][1:])}; only its data entry may")
            elif src_entry == "data" and tgt_layer not in self.private and node.kind == "export":
                self.report(where, f"data entry of part '{sp}' exports {tgt_layer or 'non-layer'} file "
                                   f"{'/'.join(tgt['rest'][1:])}; it exports only {', '.join(sorted(self.private))}/")
            elif src_entry == "model" and tgt_layer != self.inner and node.kind == "export":
                self.report(where, f"model entry of part '{sp}' exports {tgt_layer or 'non-layer'} file "
                                   f"{'/'.join(tgt['rest'][1:])}; it exports only {self.inner}/")
            return
        self.part_graph[key].setdefault(sp, set()).add(tp)
        if src_entry:
            self.report(where, f"entry of part '{sp}' reaches into part '{tp}'; an entry exports only its own part")
        kind = self.part_entry_kind(tgt, tp)
        if kind is None:
            self.report(where, f"imports internals of part '{tp}' ({'/'.join(tgt['rest'][1:])}); "
                               f"use its entry {tp}/{self.part_entry.replace('{part}', tp)}")
        elif kind == "data" and src_layer not in self.private:
            self.report(where, f"{src_layer or 'non-layer'} file imports the data entry of part '{tp}'; "
                               f"only {', '.join(sorted(self.private))}/ may")
        if tp not in parts.get(sp, []):
            self.report(where, f"part dependency {sp} -> {tp} not in parts.{key}.{sp}")

    def check_parts_config(self):
        for key, parts in self.parts.items():
            for p, deps in sorted(parts.items()):
                for d in deps:
                    if d not in parts:
                        self.violations.append(f"parts.{key}.{p}: unknown part '{d}'")
            for c in find_cycles({p: set(d) for p, d in parts.items()}):
                self.violations.append(f"parts.{key}: allowed part dependencies form a cycle: " + " -> ".join(c))

    def check_part_diagrams(self):
        for key, target in sorted(self.part_diagrams.items()):
            found = level1_diagram(self.root / target, rf"arch:level-2\s+{re.escape(key)}\b")
            if not found:
                self.violations.append(f"diagram: no Mermaid block marked '%% arch:level-2 {key}' in {target}")
                continue
            f, body = found
            self.compare_diagram(f"{f.relative_to(self.root)} (level-2 diagram of {key})", body,
                                 self.part_graph.get(key, {}), self.parts.get(key), f"parts.{key}")

    def check_diagram(self):
        found = level1_diagram(self.root / self.cfg["diagram"])
        if not found:
            self.violations.append(f"diagram: no Mermaid block marked '%% arch:level-1' in {self.cfg['diagram']}")
            return
        f, body = found
        graph = self.group_graph if self.nested else self.module_graph
        self.compare_diagram(f"{f.relative_to(self.root)} (level-1 diagram)", body, graph, self.allowed,
                             "allowedDependencies", undrawn=set(self.cfg.get("foundationModules", [])))

    def compare_diagram(self, where, body, graph, allowed, rules, undrawn=frozenset()):
        """[undrawn]: blocks whose incoming arrows need not be drawn (foundationModules, level 1 only)."""
        labels, edges = parse_diagram(body)
        blocks = sorted(graph)
        node_of = {b: i for i, names in labels.items() for b in blocks if b.lower() in names}
        block_of = {i: b for b, i in node_of.items()}
        for b in blocks:
            if b not in node_of:
                self.violations.append(f"{where}: block '{b}' exists in code but not in the diagram")

        def shown(a, b):
            return any((block_of.get(x) == a and block_of.get(y) == b) or (d and block_of.get(x) == b and block_of.get(y) == a)
                       for x, y, d in edges)
        for a in sorted(graph):
            for b in sorted(graph[a]):
                if a in node_of and b in node_of and b not in undrawn and not shown(a, b):
                    self.violations.append(f"{where}: code depends {a} -> {b}, the diagram doesn't show it")
        if allowed is not None:
            for x, y, dashed in edges:
                a, b = block_of.get(x), block_of.get(y)
                if a and b and not dashed and b not in allowed.get(a, []):
                    self.violations.append(f"{where}: diagram shows {a} -> {b}, {rules} doesn't allow it")

    def check_size_marks(self):
        """Measures every size mark (see the module docstring): a missing path is a violation, a
        mark past its lines goes to [past_marks]."""
        if self.size_marks is None:
            return
        pattern = "*.dart" if self.lang == "dart" else "*.py"
        skip = self.size_marks.get("skip", [])

        def lines(f):
            return f.read_bytes().count(b"\n")

        for path, mark in self.size_marks.get("marks", {}).items():
            target = self.root / path
            if target.is_file():
                size = lines(target)
            elif target.is_dir():
                size = sum(lines(f) for f in sorted(target.rglob(pattern))
                           if f.is_file()
                           and not any(fnmatch.fnmatch(f.relative_to(self.root).as_posix(), g) for g in skip))
            else:
                self.violations.append(f"size mark path not found: {path}")
                continue
            if size > mark:
                self.past_marks.append((path, size, mark))
        self.past_marks.sort(key=lambda p: p[1] / p[2], reverse=True)

    def run(self, closure_report=False):
        """Checks the project; with [closure_report], prints only the compile closure report (see the
        module docstring, "Closure report") and returns 0."""
        pattern, skip = ("*.dart", DART_SKIP_DIRS) if self.lang == "dart" else ("*.py", SKIP_DIRS)
        for f in sorted(self.root.rglob(pattern)):
            if not skip & set(f.relative_to(self.root).parts):
                self.check_file(f)
        if closure_report:
            for rel, chain in self.closure_report:
                print(f"{rel}: {' -> '.join(chain[1:])}")
            print(f"closure report: {len(self.closure_report)} domain file(s) and model entries impure as compiled")
            return 0
        if self.nested:
            for c in find_cycles(self.group_graph):
                self.violations.append("group cycle: " + " -> ".join(c))
        for c in find_cycles(self.module_graph):
            self.violations.append("module cycle: " + " -> ".join(c))
        self.check_parts_config()
        for key in sorted(self.part_graph):
            for c in find_cycles(self.part_graph[key]):
                self.violations.append(f"part cycle in {key}: " + " -> ".join(c))
        if self.cfg.get("diagram"):
            self.check_diagram()
        self.check_part_diagrams()
        self.check_size_marks()
        for v in self.violations:
            print("ARCH VIOLATION", v)
        if self.size_marks is not None:
            for path, size, mark in self.past_marks:
                print(f"PAST MARK {path}: {size:,} lines (mark {mark:,})")
            print(f"size marks: {len(self.size_marks.get('marks', {}))} checked, {len(self.past_marks)} past")
        scope = (f"{len(self.group_graph)} group(s), " if self.nested else "") + f"{len(self.module_graph)} module(s)"
        scope += "".join(f", {len(g)} part(s) in {k}" for k, g in sorted(self.part_graph.items()))
        for path, (imports, files) in sorted(self.harness_counts.items()):
            print(f"harness {path}: {imports} imports of module internals in {files} files")
        print(f"{len(self.violations)} violation(s) across {scope}")
        return 1 if self.violations else 0


# --- self-test (CI job `checks`) -------------------------------------------
def _self_test():
    """Builds small Dart projects with parts and checks which rules fire."""
    import contextlib
    import io
    import tempfile

    base = {
        "lib/features/m/m.dart": "export 'a/domain/t.dart' show T;\nexport 'b/presentation/w.dart' show W;\n",
        "lib/features/m/a/a.dart": "export 'domain/t.dart' show T;\n",
        "lib/features/m/a/a_data.dart": "export 'data/d.dart' show d;\n",
        "lib/features/m/a/domain/t.dart": "class T {}\n",
        "lib/features/m/a/data/d.dart": "import '../domain/t.dart';\nT d() => T();\n",
        "lib/features/m/b/b.dart": "export 'presentation/w.dart' show W;\n",
        "lib/features/m/b/domain/u.dart": "import '../../a/a.dart';\nclass U { T? t; }\n",
        "lib/features/m/b/data/e.dart": "import 'package:demo/features/m/a/a_data.dart';\nfinal e = d();\n",
        "lib/features/m/b/presentation/w.dart": "import '../../a/a.dart';\nimport '../domain/u.dart';\nclass W { T? t; U? u; }\n",
        "lib/features/n/n.dart": "import 'package:demo/features/m/m.dart';\nT? t;\n",
        "docs/parts.md": "```mermaid\nflowchart LR\n  %% arch:level-2 m\n  a[\"a<br/>base\"]\n  b --> a\n```\n",
        "docs/arch.md": "```mermaid\nflowchart LR\n  %% arch:level-1\n  n --> m\n```\n",
    }
    cfg = {"language": "dart", "modulesRoot": "lib/features", "layers": ["domain", "data", "presentation"],
           "privateLayers": ["data"], "domainForbidden": ["^package:flutter/", "^dart:ui$"], "allowedDependencies": {"m": [], "n": ["m"]},
           "parts": {"m": {"a": [], "b": ["a"]}}, "partDiagrams": {"m": "docs/parts.md"}, "diagram": "docs/arch.md"}

    def run(changes=None, cfg_changes=None):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            files = dict(base, **(changes or {}))
            files["pubspec.yaml"] = "name: demo\n"
            for rel, text in files.items():
                if text is None:
                    continue
                (root / rel).parent.mkdir(parents=True, exist_ok=True)
                (root / rel).write_text(text)
            (root / "rules.json").write_text(json.dumps(dict(cfg, **(cfg_changes or {}))))
            checker = Checker(root / "rules.json")
            with contextlib.redirect_stdout(io.StringIO()):
                checker.run()
            return checker.violations

    def expect(name, violations, *fragments):
        if not fragments:
            assert not violations, f"{name}: expected none, got {violations}"
            return
        for fragment in fragments:
            assert any(fragment in v for v in violations), f"{name}: no violation with '{fragment}' in {violations}"

    expect("clean project", run())
    expect("import past an entry",
           run({"lib/features/m/b/domain/u.dart": "import '../../a/domain/t.dart';\nclass U { T? t; }\n"}),
           "imports internals of part 'a' (domain/t.dart)")
    expect("disallowed part and cycle",
           run({"lib/features/m/a/domain/t.dart": "import '../../b/b.dart';\nclass T {}\n"}),
           "part dependency a -> b not in parts.m.a", "part cycle in m: a -> b -> a")
    expect("data entry from a domain file",
           run({"lib/features/m/b/domain/u.dart": "import '../../a/a_data.dart';\nclass U {}\n"}),
           "domain file imports the data entry of part 'a'")
    expect("entry exports data",
           run({"lib/features/m/a/a.dart": "export 'domain/t.dart' show T;\nexport 'data/d.dart' show d;\n"}),
           "entry of part 'a' exports data/ file data/d.dart")
    expect("data entry exports domain",
           run({"lib/features/m/a/a_data.dart": "export 'domain/t.dart' show T;\n"}),
           "data entry of part 'a' exports domain file domain/t.dart")
    expect("entry re-exports another part",
           run({"lib/features/m/b/b.dart": "export '../a/a.dart' show T;\n"}),
           "entry of part 'b' reaches into part 'a'")
    expect("stray files", run({"lib/features/m/stray.dart": "class S {}\n", "lib/features/m/a/loose.dart": "class L {}\n"}),
           "lib/features/m/stray.dart: file outside the parts of 'm'", "file directly in part 'a'")
    expect("own module entry from a part",
           run({"lib/features/m/b/domain/u.dart": "import '../../m.dart';\nclass U {}\n"}),
           "part 'b' imports its own module's public entry")
    expect("module entry still may not export data",
           run({"lib/features/m/m.dart": "export 'a/data/d.dart' show d;\n"}),
           "public entry exports adapter file a/data/d.dart")
    expect("diagram lacks a code dependency",
           run({"docs/parts.md": "```mermaid\nflowchart LR\n  %% arch:level-2 m\n  a\n  b\n```\n"}),
           "code depends b -> a, the diagram doesn't show it")
    expect("diagram shows a disallowed dependency",
           run({"docs/parts.md": "```mermaid\nflowchart LR\n  %% arch:level-2 m\n  b --> a\n  a --> b\n```\n"}),
           "diagram shows a -> b, parts.m doesn't allow it")
    # Foundation modules (ADR-0031): arrows into them need not be drawn on level 1, the block must be there.
    expect("a foundation module's arrow may be left out",
           run({"docs/arch.md": "```mermaid\nflowchart LR\n  %% arch:level-1\n  n\n  m\n```\n"},
               cfg_changes={"foundationModules": ["m"]}))
    expect("without the key the arrow is missing",
           run({"docs/arch.md": "```mermaid\nflowchart LR\n  %% arch:level-1\n  n\n  m\n```\n"}),
           "code depends n -> m, the diagram doesn't show it")
    expect("a foundation module still needs its block",
           run({"docs/arch.md": "```mermaid\nflowchart LR\n  %% arch:level-1\n  n\n```\n"},
               cfg_changes={"foundationModules": ["m"]}),
           "block 'm' exists in code but not in the diagram")
    expect("a drawn arrow of a foundation module is still checked",
           run({"docs/arch.md": "```mermaid\nflowchart LR\n  %% arch:level-1\n  n\n  m --> n\n```\n"},
               cfg_changes={"foundationModules": ["m"]}),
           "diagram shows m -> n, allowedDependencies doesn't allow it")
    expect("foundation modules leave level-2 diagrams as they are",
           run({"docs/parts.md": "```mermaid\nflowchart LR\n  %% arch:level-2 m\n  a\n  b\n```\n"},
               cfg_changes={"foundationModules": ["a"]}),
           "code depends b -> a, the diagram doesn't show it")
    expect("config cycle and unknown part", run(cfg_changes={"parts": {"m": {"a": ["b", "c"], "b": ["a"]}}}),
           "parts.m.a: unknown part 'c'", "allowed part dependencies form a cycle")
    expect("domain closure through a barrel that exports a widget",
           run({"lib/features/m/b/presentation/w.dart": "import 'package:flutter/widgets.dart';\nclass W {}\n",
                "lib/features/m/b/b.dart": "export 'presentation/w.dart' show W;\nexport 'domain/u.dart' show U;\n",
                "lib/features/n/domain/x.dart": "import '../../m/m.dart';\nclass X {}\n",
                "lib/features/m/m.dart": "export 'b/b.dart';\n"}),
           "lib/features/n/domain/x.dart: domain/ reaches technical library 'package:flutter/widgets.dart' "
           "through lib/features/m/m.dart -> lib/features/m/b/b.dart -> lib/features/m/b/presentation/w.dart")
    expect("a show list keeps the closure pure",
           run({"lib/features/m/b/presentation/w.dart": "import 'package:flutter/widgets.dart';\nclass W {}\n",
                "lib/features/m/b/b.dart": "export 'presentation/w.dart' show W;\nexport 'domain/u.dart' show U;\n",
                "lib/features/n/domain/x.dart": "import '../../m/m.dart' show U;\nclass X {}\n",
                "lib/features/m/m.dart": "export 'b/b.dart';\n",
                "lib/features/n/n.dart": "import 'package:demo/features/m/m.dart' show U;\nU? u;\n"}))
    expect("model entry for other parts' domain code",
           run({"lib/features/m/a/presentation/v.dart": "import 'package:flutter/widgets.dart';\nclass V {}\n",
                "lib/features/m/a/a.dart": "export 'domain/t.dart' show T;\nexport 'presentation/v.dart' show V;\n",
                "lib/features/m/a/a_model.dart": "export 'domain/t.dart' show T;\n",
                "lib/features/m/b/domain/u.dart": "import '../../a/a_model.dart';\nclass U { T? t; }\n"}))
    expect("model entry exports only domain",
           run({"lib/features/m/a/a_model.dart": "export 'data/d.dart' show d;\n"}),
           "model entry of part 'a' exports data file data/d.dart")
    expect("a direct forbidden import is reported once, by the direct rule",
           run({"lib/features/m/a/domain/t.dart": "import 'package:flutter/widgets.dart';\nclass T {}\n"}),
           "domain/ imports technical library 'package:flutter/widgets.dart'")
    # The repository's own list (review D8): the UI library and the plugins a domain file must not
    # import are reported, like Flutter itself.
    real = json.loads((Path(__file__).resolve().parent.parent / "architecture-rules.json").read_text())
    for package in ["material_ui/material_ui.dart", "record/record.dart", "audioplayers/audioplayers.dart",
                    "url_launcher/url_launcher.dart"]:
        expect(f"the repository's domainForbidden reports {package}",
               run({"lib/features/m/a/domain/t.dart": f"import 'package:{package}';\nclass T {{}}\n"},
                   cfg_changes={"domainForbidden": real["domainForbidden"]}),
               f"domain/ imports technical library 'package:{package}'")
    # Outside the modules (review "Lighting & looks", F3): the composition root uses module entries only;
    # harness code (tool/) may use internals and is counted.
    expect("the composition root imports a module's internal file",
           run({"lib/app/wiring.dart": "import '../features/m/a/data/d.dart';\nfinal x = d();\n"}),
           "lib/app/wiring.dart:1: outside the modules, imports m's internal a/data/d.dart; use m.dart")
    expect("the composition root imports a module's entry",
           run({"lib/app/wiring.dart": "import 'package:demo/features/m/m.dart';\nT? t;\n",
                "lib/main.dart": "import 'features/n/n.dart';\n"}))
    expect("shared code is not the composition root",
           run({"lib/core/x.dart": "class X {}\n"}, cfg_changes={"shared": [{"path": "lib/core"}]}))
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        files = dict(base, **{"tool/lab.dart": "import 'package:demo/features/m/a/data/d.dart';\n"
                                               "import 'package:demo/features/m/m.dart';\nfinal x = d();\n",
                              "tool/bench.dart": "import 'package:demo/features/n/n.dart';\n",
                              "pubspec.yaml": "name: demo\n"})
        for rel, text in files.items():
            (root / rel).parent.mkdir(parents=True, exist_ok=True)
            (root / rel).write_text(text)
        (root / "rules.json").write_text(json.dumps(dict(cfg, harness=["tool"])))
        checker = Checker(root / "rules.json")
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            checker.run()
        expect("harness code may import internals", checker.violations)
        assert checker.harness_counts == {"tool": [1, 1]}, checker.harness_counts
        assert "harness tool: 1 imports of module internals in 1 files" in out.getvalue(), out.getvalue()
    # Store-only code (plan kritzel-ai-provider): a part reached only through the module's store entry, which only
    # the store wiring imports.
    store_cfg = {"storeEntry": "{module}_store.dart", "storeWiring": "lib/app/store_wiring.dart",
                 "storeParts": {"m": ["s"]}, "parts": {"m": {"a": [], "b": ["a"], "s": ["a"]}}}
    store_files = {"lib/features/m/s/s.dart": "export 'presentation/x.dart' show S;\n",
                   "lib/features/m/s/presentation/x.dart": "import '../../a/a.dart';\nclass S { T? t; }\n",
                   "lib/features/m/m_store.dart": "export 's/s.dart' show S;\n",
                   "lib/app/store_wiring.dart": "import 'package:demo/features/m/m_store.dart';\nS? s;\n",
                   "docs/parts.md": "```mermaid\nflowchart LR\n  %% arch:level-2 m\n  b --> a\n  s --> a\n```\n"}
    expect("the store entry from the store wiring", run(store_files, cfg_changes=store_cfg))
    expect("the store entry from elsewhere",
           run(dict(store_files, **{"lib/app/other.dart": "import '../features/m/m_store.dart';\n",
                                    "lib/features/m/m.dart": "export 'm_store.dart' show S;\n"}), cfg_changes=store_cfg),
           "lib/app/other.dart:1: only lib/app/store_wiring.dart may import m's store entry m_store.dart",
           "imports the store entry m_store.dart inside 'm'")
    two_store = dict(store_cfg, storeParts={"m": ["s", "p"]}, parts={"m": {"a": [], "b": ["a"], "s": ["a"], "p": ["s"]}})
    expect("a store-only part from another store-only part along its dependency",
           run(dict(store_files, **{"lib/features/m/p/p.dart": "export 'presentation/y.dart' show P;\n",
                                    "lib/features/m/p/presentation/y.dart": "import '../../s/s.dart';\nclass P { S? s; }\n",
                                    "docs/parts.md": "```mermaid\nflowchart LR\n  %% arch:level-2 m\n  b --> a\n  s --> a\n  p --> s\n```\n"}),
               cfg_changes=two_store))
    expect("a store-only part from an ordinary part",
           run(dict(store_files, **{"lib/features/m/b/presentation/z.dart": "import '../../s/s.dart';\nS? s;\n"}),
               cfg_changes=store_cfg),
           "store-only part 's' is reached only through the store entry m_store.dart")
    expect("a store-only part from the public entry",
           run(dict(store_files, **{"lib/features/m/m.dart": "export 's/s.dart' show S;\n"}), cfg_changes=store_cfg),
           "store-only part 's' is reached only through the store entry m_store.dart")
    # Size marks (review "Lights & stage" H8): a past mark is reported, never a violation; a missing path is one.
    big = "x\n" * 30
    marks_files = {"lib/features/m/a/domain/big.dart": big, "lib/features/m/a/domain/big.g.dart": "x\n" * 100}
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        files = dict(base, **marks_files, **{"pubspec.yaml": "name: demo\n"})
        for rel, text in files.items():
            (root / rel).parent.mkdir(parents=True, exist_ok=True)
            (root / rel).write_text(text)
        a_lines = sum(f.read_bytes().count(b"\n") for f in (root / "lib/features/m/a").rglob("*.dart")
                      if not f.name.endswith(".g.dart"))
        (root / "rules.json").write_text(json.dumps(dict(cfg, sizeMarks={
            "skip": ["*.g.dart"],
            "marks": {"lib/features/m/a": 20, "lib/features/m/a/domain/t.dart": 5, "lib/features/m/b": 10_000}})))
        checker = Checker(root / "rules.json")
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = checker.run()
        expect("a folder past its mark is no violation", checker.violations)
        assert code == 0, code
        text = out.getvalue()
        assert f"PAST MARK lib/features/m/a: {a_lines:,} lines (mark 20)" in text, text
        assert a_lines < 100, "a skipped file is left out of a folder's sum"
        assert "lib/features/m/a/domain/t.dart" not in text, "a file under its mark is not printed"
        assert "lib/features/m/b:" not in text, text
        assert "size marks: 3 checked, 1 past" in text, text
    expect("a size mark whose path doesn't exist",
           run(cfg_changes={"sizeMarks": {"marks": {"lib/features/m/gone": 10}}}),
           "size mark path not found: lib/features/m/gone")
    # Module model entries and root entries (ADR-0040): pure by the compile closure, whatever `show` says.
    model_cfg = {"moduleModelEntry": "{module}_model.dart", "rootEntries": {"m": ["m_stage.dart"]}}
    widget = {"lib/features/m/b/presentation/w.dart": "import 'package:flutter/widgets.dart';\nclass W {}\n"}
    expect("another module imports a pure model entry",
           run({"lib/features/m/m_model.dart": "export 'a/a.dart' show T;\n",
                "lib/features/n/domain/x.dart": "import '../../m/m_model.dart';\nclass X { T? t; }\n"},
               cfg_changes=model_cfg))
    expect("a model entry exports a widget file",
           run(dict(widget, **{"lib/features/m/m_model.dart": "export 'b/presentation/w.dart' show W;\n"}),
               cfg_changes=model_cfg),
           "model entry's compile closure holds 'lib/features/m/b/presentation/w.dart'")
    expect("a model entry pure by its show list but impure as compiled",
           run(dict(widget, **{"lib/features/m/b/b.dart": "export 'presentation/w.dart' show W;\n"
                                                          "export 'domain/u.dart' show U;\n",
                               "lib/features/m/m_model.dart": "export 'b/b.dart' show U;\n"}),
               cfg_changes=model_cfg),
           "model entry's compile closure holds 'lib/features/m/b/presentation/w.dart' "
           "(through lib/features/m/m_model.dart -> lib/features/m/b/b.dart)")
    expect("a model entry reaches a forbidden library through a domain file",
           run({"lib/features/m/a/domain/t.dart": "import 'dart:ui';\nclass T {}\n",
                "lib/features/m/m_model.dart": "export 'a/a.dart' show T;\n"}, cfg_changes=model_cfg),
           "model entry's compile closure holds 'dart:ui'")
    expect("a model entry exports a data file that is not a named reader",
           run({"lib/features/m/m_model.dart": "export 'a/data/d.dart' show d;\n"}, cfg_changes=model_cfg),
           "model entry's compile closure holds 'lib/features/m/a/data/d.dart'")
    reader_files = {"lib/features/m/a/data/r.dart": "import 'd.dart';\nimport '../domain/t.dart';\nT r() => d();\n",
                    "lib/features/m/m_model.dart": "export 'a/data/r.dart' show r;\n"}
    expect("a model entry exports a named reader with the data files beside it",
           run(reader_files, cfg_changes=dict(model_cfg, modelEntryReaders={"m": ["a/data/r.dart"]})))
    expect("a named reader still may not reach a forbidden library",
           run(dict(reader_files, **{"lib/features/m/a/data/d.dart": "import 'package:flutter/widgets.dart';\n"
                                                                     "import '../domain/t.dart';\nT d() => T();\n"}),
               cfg_changes=dict(model_cfg, modelEntryReaders={"m": ["a/data/r.dart"]})),
           "model entry's compile closure holds 'package:flutter/widgets.dart'")
    expect("the module's own part imports its model entry",
           run({"lib/features/m/m_model.dart": "export 'a/a.dart' show T;\n",
                "lib/features/m/b/domain/u.dart": "import '../../m_model.dart';\nclass U { T? t; }\n"},
               cfg_changes=model_cfg),
           "imports its own module's entry m_model.dart")
    stage_files = {"lib/features/m/m_stage.dart": "export 'b/b.dart' show W;\n"}
    expect("code outside the modules imports a root entry and a model entry",
           run(dict(stage_files, **{"lib/features/m/m_model.dart": "export 'a/a.dart' show T;\n",
                                    "lib/app/stage.dart": "import '../features/m/m_stage.dart';\n"
                                                          "import '../features/m/m_model.dart';\n"}),
               cfg_changes=model_cfg))
    expect("a module imports another module's root entry",
           run(dict(stage_files, **{"lib/features/n/n.dart": "import 'package:demo/features/m/m_stage.dart';\n"}),
               cfg_changes=model_cfg),
           "imports m/m_stage.dart, which only code outside the modules may import")
    expect("without the keys a model entry is a stray file",
           run({"lib/features/m/m_model.dart": "export 'a/a.dart' show T;\n"}),
           "lib/features/m/m_model.dart: file outside the parts of 'm'")
    expect("modules without parts are unchanged",
           run({"lib/features/n/n.dart": "import 'package:demo/features/m/a/domain/t.dart';\nT? t;\n"}),
           "imports internals of 'm' (a/domain/t.dart)")
    # The closure report (plan module-model-entries): what the purity rule on the compile closure would report.
    def report_of(changes=None, cfg_changes=None):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            files = dict(base, **(changes or {}))
            files["pubspec.yaml"] = "name: demo\n"
            for rel, text in files.items():
                (root / rel).parent.mkdir(parents=True, exist_ok=True)
                (root / rel).write_text(text)
            (root / "rules.json").write_text(json.dumps(dict(cfg, **(cfg_changes or {}))))
            checker = Checker(root / "rules.json")
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                code = checker.run(closure_report=True)
            assert code == 0, code
            return dict(checker.closure_report), out.getvalue()

    barrel_widget = dict(widget, **{"lib/features/m/b/b.dart": "export 'presentation/w.dart' show W;\n"
                                                                "export 'domain/u.dart' show U;\n",
                                    "lib/features/m/m.dart": "export 'b/b.dart';\n"})
    found, text = report_of(dict(barrel_widget, **{
        "lib/features/n/domain/x.dart": "import '../../m/m.dart' show U;\nclass X {}\n"}))
    assert found.get("lib/features/n/domain/x.dart") == [
        "lib/features/n/domain/x.dart", "lib/features/m/m.dart", "lib/features/m/b/b.dart",
        "lib/features/m/b/presentation/w.dart"], found
    assert ("lib/features/n/domain/x.dart: lib/features/m/m.dart -> lib/features/m/b/b.dart -> "
            "lib/features/m/b/presentation/w.dart") in text, text
    assert "closure report: 1 domain file(s)" in text, text
    found, _ = report_of(dict(barrel_widget, **{
        "lib/features/m/m_model.dart": "export 'a/a.dart' show T;\n",
        "lib/features/n/domain/x.dart": "import '../../m/m_model.dart';\nclass X {}\n"}), cfg_changes=model_cfg)
    assert "lib/features/n/domain/x.dart" not in found and "lib/features/m/m_model.dart" not in found, found
    found, _ = report_of(dict(barrel_widget, **{"lib/features/m/b/b_model.dart": "export '../b/b.dart' show U;\n"}))
    assert found.get("lib/features/m/b/b_model.dart", [])[-1:] == ["lib/features/m/b/presentation/w.dart"], found
    found, _ = report_of({"lib/features/m/b/domain/u.dart": "import '../../a/a_data.dart';\nclass U {}\n"})
    assert found.get("lib/features/m/b/domain/u.dart", [])[-1:] == ["lib/features/m/a/data/d.dart"], found
    found, _ = report_of(dict(reader_files, **{
        "lib/features/m/b/domain/u.dart": "import '../../m_model.dart';\nclass U {}\n"}),
        cfg_changes=dict(model_cfg, modelEntryReaders={"m": ["a/data/r.dart"]}))
    assert "lib/features/m/m_model.dart" not in found, found
    found, _ = report_of({"lib/features/m/a/domain/t.dart": "part 'p.dart';\nclass T {}\n",
                          "lib/features/m/a/domain/p.dart": "part of 't.dart';\n",
                          "lib/features/m/b/domain/u.dart": "part '../presentation/v.dart';\nclass U {}\n",
                          "lib/features/m/b/presentation/v.dart": "part of '../domain/u.dart';\n"})
    assert "lib/features/m/a/domain/t.dart" not in found and "lib/features/m/a/domain/p.dart" not in found, found
    assert found.get("lib/features/m/b/domain/u.dart", [])[-1:] == ["lib/features/m/b/presentation/v.dart"], found
    print("check_boundaries self-test passed")


if __name__ == "__main__":
    args = sys.argv[1:]
    if args == ["--self-test"]:
        _self_test()
    else:
        report = "--closure-report" in args
        args = [a for a in args if a != "--closure-report"]
        sys.exit(Checker(args[0] if args else "architecture-rules.json").run(closure_report=report))
