#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Prepare a source tree for the F-Droid build (plan build-flavours, fdroid/README.md).

    python3 scripts/fdroid_prepare.py <tree>              # a copy (no .git): drop the Play-only packages, check it
    python3 scripts/fdroid_prepare.py . --in-place        # a git checkout itself (CI's fresh, disposable checkout)
    python3 scripts/fdroid_prepare.py <tree> --check      # change nothing, only check
    python3 scripts/fdroid_prepare.py --self-test

Flutter registers every plugin in pubspec.yaml for every Android flavour, so a Play-only package (listed in
<tree>/fdroid/play_only_packages.txt) has to leave the F-Droid tree's pubspec.yaml, and no Dart file the F-Droid
entry (lib/main_fdroid.dart) reaches may import it. Preparing removes the listed packages from pubspec.yaml
(`dependencies`, `dev_dependencies`, `dependency_overrides`); run `flutter pub get` afterwards. The check fails
(exit 1) when a file in lib/main_fdroid.dart's import closure imports a listed package or lib/app/store_wiring.dart
(the store builds' adapters), or, in a prepared tree (no listed package left in pubspec.yaml), when pubspec.lock still
holds a listed package (another package needs it). test/architecture/fdroid_closure_test.dart checks the closure in
every `flutter test` too. Refuses to change a git checkout (a tree with .git, e.g. the one you work in) without
--in-place: prepare a copy without .git, or pass --in-place in a disposable checkout (CI, F-Droid's build server).
Python 3, standard library only.
"""
import argparse
import re
import sys
import tempfile
from pathlib import Path

LIST = Path("fdroid/play_only_packages.txt")
ENTRY = Path("lib/main_fdroid.dart")
STORE_WIRING = Path("lib/app/store_wiring.dart")
SECTIONS = ("dependencies:", "dev_dependencies:", "dependency_overrides:")
DIRECTIVE = re.compile(r"""^\s*(?:import|export|part)\s+(['"])([^'"]+)\1((?:\s*if\s*\([^)]*\)\s*['"][^'"]+['"])*)""",
                       re.MULTILINE)
CONDITIONAL = re.compile(r"""if\s*\([^)]*\)\s*['"]([^'"]+)['"]""")


def listed_packages(tree):
    """The package names in [tree]'s list (comments and blank lines skipped)."""
    path = tree / LIST
    if not path.is_file():
        sys.exit(f"{path}: no list of Play-only packages")
    names = []
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.split("#", 1)[0].strip()
        if line:
            names.append(line)
    return names


def package_name(tree):
    match = re.search(r"^name:\s*([A-Za-z0-9_]+)", (tree / "pubspec.yaml").read_text(encoding="utf-8"), re.MULTILINE)
    if not match:
        sys.exit(f"{tree / 'pubspec.yaml'}: no package name")
    return match.group(1)


def direct_dependencies(pubspec):
    """The package names declared in [pubspec]'s dependency sections."""
    names, section = set(), False
    for line in pubspec.splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if not line.startswith(" "):
            section = line.strip() in SECTIONS
        elif section and re.match(r"^  [A-Za-z0-9_]+:", line):
            names.add(line.strip().split(":", 1)[0])
    return names


def without_packages(pubspec, packages):
    """[pubspec] without the entries (and their nested lines) of [packages] in the dependency sections."""
    out, section, dropping = [], False, False
    for line in pubspec.splitlines(keepends=True):
        blank = not line.strip() or line.lstrip().startswith("#")
        if not blank and not line.startswith(" "):
            section, dropping = line.strip() in SECTIONS, False
        elif section and not blank:
            entry = re.match(r"^  ([A-Za-z0-9_]+):", line)
            if entry:
                dropping = entry.group(1) in packages
            elif not line.startswith("   "):
                dropping = False
        if dropping and not blank:
            continue
        out.append(line)
    return "".join(out)


def locked_packages(lock):
    """The package names in a pubspec.lock's `packages:` section."""
    names, inside = set(), False
    for line in lock.splitlines():
        if not line.startswith(" ") and line.strip():
            inside = line.strip() == "packages:"
        elif inside:
            entry = re.match(r"^  ([A-Za-z0-9_]+):\s*$", line)
            if entry:
                names.add(entry.group(1))
    return names


def directives(source):
    """Every URI a Dart [source] imports, exports or includes (conditional ones too), comments skipped."""
    code = "\n".join(line for line in source.splitlines() if not line.lstrip().startswith("//"))
    uris = []
    for match in DIRECTIVE.finditer(code):
        uris.append(match.group(2))
        uris.extend(CONDITIONAL.findall(match.group(3)))
    return uris


def closure_offenders(tree, packages):
    """(file, uri) for every directive in the entry's closure that names a listed package or the store wiring."""
    own = package_name(tree)
    lib = (tree / "lib").resolve()
    store_wiring = (tree / STORE_WIRING).resolve()
    entry = (tree / ENTRY).resolve()
    if not entry.is_file():
        sys.exit(f"{tree / ENTRY}: no F-Droid entry point")
    seen, todo, offenders = set(), [entry], []
    while todo:
        file = todo.pop()
        if file in seen:
            continue
        seen.add(file)
        for uri in directives(file.read_text(encoding="utf-8")):
            if uri.startswith("dart:"):
                continue
            if uri.startswith("package:"):
                name, _, rest = uri[len("package:"):].partition("/")
                if name in packages:
                    offenders.append((file, uri))
                    continue
                if name != own:
                    continue
                target = (lib / rest).resolve()
            else:
                target = (file.parent / uri).resolve()
            if target == store_wiring:
                offenders.append((file, uri))
                continue
            if target.suffix == ".dart" and target.is_file():
                todo.append(target)
    return sorted(offenders), len(seen)


def check(tree, quiet=False, lock_check=True):
    packages = set(listed_packages(tree))
    offenders, files = closure_offenders(tree, packages)
    problems = [f"{file.relative_to(tree.resolve())}: imports {uri}, which the F-Droid build must not reach"
                for file, uri in offenders]
    pubspec = (tree / "pubspec.yaml").read_text(encoding="utf-8")
    prepared = not (direct_dependencies(pubspec) & packages)
    lock = tree / "pubspec.lock"
    if lock_check and prepared and lock.is_file():
        for name in sorted(locked_packages(lock.read_text(encoding="utf-8")) & packages):
            problems.append(f"pubspec.lock: still holds {name} (another package needs it); run `flutter pub get` "
                            "after preparing, or drop the package that pulls it in")
    if not quiet:
        for problem in problems:
            print(f"F-DROID: {problem}")
        print(f"F-Droid check: {len(packages)} Play-only package(s) listed, {files} file(s) reached from {ENTRY}, "
              f"pubspec.yaml {'prepared' if prepared else 'not prepared'}: "
              f"{'ok' if not problems else f'{len(problems)} problem(s)'}")
    return 1 if problems else 0


def prepare(tree, quiet=False):
    packages = set(listed_packages(tree))
    pubspec_path = tree / "pubspec.yaml"
    pubspec = pubspec_path.read_text(encoding="utf-8")
    removed = sorted(direct_dependencies(pubspec) & packages)
    if removed:
        pubspec_path.write_text(without_packages(pubspec, packages), encoding="utf-8")
    if not quiet:
        print(f"Removed from {pubspec_path}: {', '.join(removed) if removed else 'nothing'}"
              + ("; run `flutter pub get` next, then --check" if removed else ""))
    # The closure only: pubspec.lock still names the removed packages until `flutter pub get` (plan subscription:
    # the first listed packages showed it); `--check` after it covers the lock.
    return check(tree, quiet, lock_check=False)


def self_test():
    """A temporary tree with a fake Play-only package: prepare, then the closure and the lock checks."""
    ok = True

    def expect(name, got, wanted):
        nonlocal ok
        good = got == wanted
        ok &= good
        print(f"self-test {name}: {got!r} (expected {wanted!r}) {'ok' if good else 'WRONG'}")

    with tempfile.TemporaryDirectory() as tmp:
        tree = Path(tmp)

        def write(path, text):
            (tree / path).parent.mkdir(parents=True, exist_ok=True)
            (tree / path).write_text(text, encoding="utf-8")

        write(LIST, "# comment\nfake_billing\n\n")
        write("pubspec.yaml", "name: demo\n\ndependencies:\n  flutter:\n    sdk: flutter\n  fake_billing: ^1.0.0\n"
                              "  http: ^1.0.0\n  fake_git:\n    git:\n      url: x\n\n"
                              "dev_dependencies:\n  # tools\n  fake_billing:\n    path: ../x\n  test: any\n\n"
                              "flutter:\n  assets:\n    - fake_billing/\n")
        write("pubspec.lock", "packages:\n  fake_billing:\n    dependency: direct\n  http:\n    dependency: direct\n"
                              "sdks:\n  dart: any\n")
        write("lib/main.dart", "import 'app/store_wiring.dart';\nimport 'package:fake_billing/b.dart';\n")
        write("lib/main_fdroid.dart", "import 'dart:io';\nimport 'app/run.dart';\n// import 'app/store_wiring.dart';\n")
        write("lib/app/run.dart", "import 'package:demo/app/shared.dart'\n    show x;\nimport 'package:http/http.dart';\n")
        write("lib/app/shared.dart", "export 'other.dart' if (dart.library.io) 'io.dart';\n")
        write("lib/app/other.dart", "")
        write("lib/app/io.dart", "")
        write("lib/app/store_wiring.dart", "import 'package:fake_billing/b.dart';\n")

        expect("clean closure, unprepared tree", check(tree, quiet=True), 0)
        expect("prepare (the stale lock is left for --check after pub get)", prepare(tree, quiet=True), 0)
        expect("the check before pub get (the stale lock still holds the package)", check(tree, quiet=True), 1)
        pubspec = (tree / "pubspec.yaml").read_text(encoding="utf-8")
        expect("prepared dependencies", sorted(direct_dependencies(pubspec)), ["fake_git", "flutter", "http", "test"])
        expect("other sections kept", "    - fake_billing/" in pubspec and "      url: x" in pubspec, True)
        write("pubspec.lock", "packages:\n  http:\n    dependency: direct\n")
        expect("prepared tree, fresh lock", check(tree, quiet=True), 0)
        write("lib/app/io.dart", "import 'package:fake_billing/b.dart';\n")
        expect("a conditional import of the package", check(tree, quiet=True), 1)
        write("lib/app/io.dart", "")
        write("lib/app/other.dart", "import '../app/store_wiring.dart';\n")
        expect("the store wiring reached", check(tree, quiet=True), 1)
        write("lib/app/other.dart", "import 'package:demo/app/store_wiring.dart';\n")
        expect("the store wiring as a package URI", check(tree, quiet=True), 1)
        write("lib/app/other.dart", "")
        expect("clean again", check(tree, quiet=True), 0)
        (tree / ".git").mkdir()
        expect("refuses a git checkout without --in-place", main_args([str(tree)], quiet=True), 2)
        expect("prepares a git checkout with --in-place", main_args([str(tree), "--in-place"], quiet=True), 0)
    print("self-test passed" if ok else "self-test FAILED")
    return 0 if ok else 1


def main_args(argv, quiet=False):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("tree", nargs="?", help="the source tree to prepare or check")
    parser.add_argument("--in-place", action="store_true", help="allow changing this checkout itself")
    parser.add_argument("--check", action="store_true", help="change nothing, only check")
    parser.add_argument("--self-test", action="store_true", help="check the script on a temporary tree")
    args = parser.parse_args(argv)
    if args.self_test:
        return self_test()
    if not args.tree:
        parser.error("name a tree or use --self-test")
    tree = Path(args.tree)
    if not (tree / "pubspec.yaml").is_file():
        parser.error(f"{tree}: no pubspec.yaml")
    if args.check:
        return check(tree, quiet)
    if (tree / ".git").exists() and not args.in_place:
        if not quiet:
            print(f"{tree}: a git checkout; prepare a copy without .git, or pass --in-place in a disposable checkout",
                  file=sys.stderr)
        return 2
    return prepare(tree, quiet)


if __name__ == "__main__":
    sys.exit(main_args(sys.argv[1:]))
