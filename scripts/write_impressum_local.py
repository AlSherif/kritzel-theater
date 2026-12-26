#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Write the git-ignored assets/legal/impressum.local.json from environment variables (owner, 2026-12-26: option B).

The repository is public, so the owner's private Impressum details never go into a tracked file.
The website build (.github/workflows/pages.yml), the release check on a tag (ci.yml) and a local
store build read them from this file, merged over the committed assets/legal/impressum.json
(scripts/impressum.py; lib/app/impressum.dart). In GitHub Actions the variables come from the
repository secrets of the same names; locally, export them first or write the file by hand.

    IMPRESSUM_NAME, IMPRESSUM_STREET, IMPRESSUM_POSTAL_CODE, IMPRESSUM_CITY   required
    IMPRESSUM_PHONE                                                           may be empty or unset (not shown then)
    IMPRESSUM_VAT_ID, IMPRESSUM_SUPERVISORY_AUTHORITY                         optional: only when set, they override
                                                                              the committed vatId / supervisoryAuthority

It never prints a value: a missing required variable is reported by its name, and the exit status is 1.

Run: python3 scripts/write_impressum_local.py [--out PATH]
Self-test: python3 scripts/write_impressum_local.py --self-test
"""
import argparse
import json
import os
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import impressum as impressum_files  # noqa: E402

REQUIRED = {"name": "IMPRESSUM_NAME", "street": "IMPRESSUM_STREET", "postalCode": "IMPRESSUM_POSTAL_CODE",
            "city": "IMPRESSUM_CITY"}
MAY_BE_EMPTY = {"phone": "IMPRESSUM_PHONE"}
OPTIONAL = {"vatId": "IMPRESSUM_VAT_ID", "supervisoryAuthority": "IMPRESSUM_SUPERVISORY_AUTHORITY"}
COMMENT = ("The owner's private Impressum details: git-ignored, never commit this file (the repository is public). "
           "Written by scripts/write_impressum_local.py or by hand; merged over impressum.json by every reader.")


def values_from(env) -> tuple:
    """(fields, missing variable names) from [env]."""
    def get(var):
        return " ".join((env.get(var) or "").split())  # one line, no stray whitespace
    fields, missing = {}, []
    for key, var in REQUIRED.items():
        fields[key] = get(var)
        if not fields[key]:
            missing.append(var)
    for key, var in MAY_BE_EMPTY.items():
        fields[key] = get(var)
    for key, var in OPTIONAL.items():
        if get(var):
            fields[key] = get(var)
    for key, value in fields.items():
        if impressum_files.PLACEHOLDER.search(value):
            missing.append(f"{REQUIRED.get(key) or MAY_BE_EMPTY.get(key) or OPTIONAL[key]} (holds a <<…>> placeholder)")
    return fields, missing


def write(fields: dict, out: Path) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"_comment": COMMENT, **fields}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    out.chmod(0o600)


def self_test() -> int:
    failures = []

    def expect(name, ok):
        print(("ok   " if ok else "FAIL ") + name)
        if not ok:
            failures.append(name)

    env = {"IMPRESSUM_NAME": " Erika  Mustermann ", "IMPRESSUM_STREET": "Musterstraße 1",
           "IMPRESSUM_POSTAL_CODE": "12345", "IMPRESSUM_CITY": "Musterstadt", "IMPRESSUM_PHONE": ""}
    fields, missing = values_from(env)
    expect("the required fields and an empty phone", not missing and fields == {
        "name": "Erika Mustermann", "street": "Musterstraße 1", "postalCode": "12345", "city": "Musterstadt",
        "phone": ""})
    expect("an unset phone reads as empty", values_from({k: v for k, v in env.items() if k != "IMPRESSUM_PHONE"})[0]
           ["phone"] == "")
    fields, _ = values_from({**env, "IMPRESSUM_VAT_ID": "DE123456789", "IMPRESSUM_SUPERVISORY_AUTHORITY": ""})
    expect("a set VAT ID overrides; an empty authority stays out",
           fields.get("vatId") == "DE123456789" and "supervisoryAuthority" not in fields)
    _, missing = values_from({**env, "IMPRESSUM_CITY": "  ", "IMPRESSUM_NAME": ""})
    expect("missing required variables are named", missing == ["IMPRESSUM_NAME", "IMPRESSUM_CITY"])
    _, missing = values_from({**env, "IMPRESSUM_STREET": "<<STREET_AND_NUMBER>>"})
    expect("a placeholder is refused", len(missing) == 1 and missing[0].startswith("IMPRESSUM_STREET"))
    with tempfile.TemporaryDirectory() as tmp:
        legal = Path(tmp) / "assets" / "legal"
        legal.mkdir(parents=True)
        committed = legal / "impressum.json"
        committed.write_text(json.dumps({"name": "<<OWNER_NAME>>", "city": "<<CITY>>", "phone": "<<PHONE_OR_EMPTY>>",
                                         "email": "hello@kritzeltheater.app", "_comment": "fill"}), encoding="utf-8")
        write(values_from(env)[0], impressum_files.local_path(committed))
        merged = impressum_files.load(committed)
        expect("the written file merges over the committed one", merged["name"] == "Erika Mustermann"
               and merged["phone"] == "" and merged["email"] == "hello@kritzeltheater.app"
               and merged["_comment"] == "fill")
        expect("the file is readable by the owner only",
               os.name != "posix" or (impressum_files.local_path(committed).stat().st_mode & 0o077) == 0)
    print("self-test " + ("passed" if not failures else f"failed: {len(failures)}"))
    return 1 if failures else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", default=str(impressum_files.local_path(impressum_files.IMPRESSUM)))
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    fields, missing = values_from(os.environ)
    if missing:
        print("impressum: not written; set " + ", ".join(missing), file=sys.stderr)
        return 1
    write(fields, Path(args.out))
    print(f"impressum: wrote {len(fields)} fields to {args.out} (git-ignored; never commit it)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
