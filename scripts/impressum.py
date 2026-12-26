# SPDX-License-Identifier: AGPL-3.0-or-later
"""The Impressum's two files, shared by the scripts that read them (owner, 2026-12-26: option B).

The repository is public, so the owner's private details never go into a tracked file or into git
history. `assets/legal/impressum.json` is committed and keeps a `<<…>>` placeholder in each private
field (PRIVATE_FIELDS); the real values live in the git-ignored sibling `impressum.local.json`,
written by scripts/write_impressum_local.py from environment variables (the repository secrets in
GitHub Actions) or by hand. Every reader merges the local file over the committed one: the website
build, the release-text check and the app's "About and legal" (lib/app/impressum.dart).

`tracked_problems` is the guard against committing real data: the committed file must keep its
placeholders in the private fields, and the local file must be git-ignored and untracked.
"""
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IMPRESSUM = ROOT / "assets" / "legal" / "impressum.json"
LOCAL_NAME = "impressum.local.json"

# The owner's private details: placeholders in the committed file, values only in the local file.
PRIVATE_FIELDS = ("name", "street", "postalCode", "city", "phone")

PLACEHOLDER = re.compile(r"<<[^>]*>>")


def local_path(committed: Path) -> Path:
    """The git-ignored override next to [committed]."""
    return committed.with_name(LOCAL_NAME)


def merge(committed: dict, override: dict, name: str = LOCAL_NAME) -> dict:
    """[committed] with [override]'s fields over it; comments (keys starting with "_") stay the committed file's.

    Every field of the override must be a string (a hand-written `"postalCode": 12345` would pass the checks here but
    break the app's reader); the error names the field, never its value.
    """
    if not isinstance(override, dict):
        raise ValueError(f"{name}: not an object")
    fields = {key: value for key, value in override.items() if not key.startswith("_")}
    wrong = sorted(key for key, value in fields.items() if not isinstance(value, str))
    if wrong:
        raise ValueError(f"{name}: {', '.join(wrong)} must be text (a JSON string, \"\" for none)")
    return {**committed, **fields}


def load(committed: Path) -> dict:
    """The committed Impressum with the local override's fields over it (when the override exists)."""
    data = json.loads(committed.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError(f"{committed.name}: not an object")
    local = local_path(committed)
    if local.exists():
        data = merge(data, json.loads(local.read_text(encoding="utf-8")))
    return data


def placeholder_fields(data: dict) -> list:
    """The fields of [data] (comments aside) that still hold a placeholder."""
    return [key for key, value in data.items()
            if not key.startswith("_") and isinstance(value, str) and PLACEHOLDER.search(value)]


def tracked_problems(root: Path) -> list:
    """Why the committed Impressum (or the local file's git status) could leak private details; never names a value."""
    problems = []
    committed = root / "assets" / "legal" / "impressum.json"
    rel = committed.relative_to(root).as_posix()
    local_rel = local_path(committed).relative_to(root).as_posix()
    data = json.loads(committed.read_text(encoding="utf-8"))
    for key in PRIVATE_FIELDS:
        value = data.get(key)
        if not isinstance(value, str) or not PLACEHOLDER.fullmatch(value.strip()):
            problems.append(f"{rel}: \"{key}\" must stay a <<…>> placeholder (the repository is public); the real "
                            f"value goes into {local_rel} (git-ignored) or the repository secret")
    if (root / ".git").exists():
        def git(*args):
            return subprocess.run(["git", "-C", str(root), *args], capture_output=True, text=True).returncode
        if git("ls-files", "--error-unmatch", "--", local_rel) == 0:
            problems.append(f"{local_rel} is tracked by git; remove it from the index (git rm --cached) and from history")
        elif git("check-ignore", "-q", "--", local_rel) != 0:
            problems.append(f"{local_rel} is not git-ignored; add it to .gitignore")
    return problems
