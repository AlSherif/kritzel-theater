# SPDX-License-Identifier: AGPL-3.0-or-later
"""Picks the outdated Actions caches of one branch: within each cache family, all but the most recently used.

Reads `gh cache list --json id,key,lastAccessedAt` (a JSON list) on stdin and prints one cache id per line to delete.
A family is the cache key without its trailing content hash (a run of at least 16 hex digits): e.g.
`native-android-x64-Linux-X64-flutter-3.50.2-<hash of pubspec>` keeps only its newest dependency state. Keys without
such a hash are left alone. Run with `--self-test` to check the selection (CI job `checks`).
"""
import json
import re
import sys

_HASH_SUFFIX = re.compile(r"-[0-9a-f]{16,}$")


def family(key):
    """The key without its trailing content hash, or None if it has none."""
    stripped = _HASH_SUFFIX.sub("", key)
    return stripped if stripped != key else None


def outdated(caches):
    """Ids of every cache that isn't the most recently used of its family."""
    newest = {}
    for cache in caches:
        fam = family(cache["key"])
        if fam is None:
            continue
        best = newest.get(fam)
        if best is None or cache["lastAccessedAt"] > best["lastAccessedAt"]:
            newest[fam] = cache
    keep = {c["id"] for c in newest.values()}
    return [c["id"] for c in caches if family(c["key"]) is not None and c["id"] not in keep]


def _self_test():
    caches = [
        {"id": 1, "key": "native-android-x64-Linux-X64-flutter-3.50.2-" + "a" * 64, "lastAccessedAt": "2026-12-10T01:00:00Z"},
        {"id": 2, "key": "native-android-x64-Linux-X64-flutter-3.50.2-" + "b" * 64, "lastAccessedAt": "2026-12-16T01:00:00Z"},
        {"id": 3, "key": "native-android-x64-Linux-X64-flutter-3.50.2-" + "c" * 64, "lastAccessedAt": "2026-12-12T01:00:00Z"},
        {"id": 4, "key": "flutter-pub-linux-stable-3.50.2-x64-" + "d" * 40 + "-" + "e" * 64, "lastAccessedAt": "2026-12-01T00:00:00Z"},
        {"id": 5, "key": "flutter-pub-linux-stable-3.50.2-x64-" + "d" * 40 + "-" + "f" * 64, "lastAccessedAt": "2026-12-02T00:00:00Z"},
        {"id": 6, "key": "setup-java-Linux-x64-gradle-" + "1" * 64, "lastAccessedAt": "2026-12-01T00:00:00Z"},
        {"id": 7, "key": "some-cache-without-hash", "lastAccessedAt": "2026-01-01T00:00:00Z"},
        {"id": 8, "key": "some-cache-without-hash", "lastAccessedAt": "2026-02-01T00:00:00Z"},
    ]
    assert family("setup-java-Linux-x64-gradle-" + "1" * 64) == "setup-java-Linux-x64-gradle"
    assert family("flutter-linux-stable-3.50.2-x64-" + "d" * 40) == "flutter-linux-stable-3.50.2-x64"
    assert family("short-abc123") is None
    got = sorted(outdated(caches))
    assert got == [1, 3, 4], got
    assert outdated([]) == []
    print("prune_caches self-test passed")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        _self_test()
    else:
        for cache_id in outdated(json.load(sys.stdin)):
            print(cache_id)
