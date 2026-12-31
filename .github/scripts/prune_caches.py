# SPDX-License-Identifier: AGPL-3.0-or-later
"""Picks the outdated Actions caches of one branch: within each cache family, all but the newest.

Reads `gh cache list --json id,key,createdAt` (a JSON list) on stdin and prints one cache id per line to delete.
A family is the cache key without its trailing content hash (a run of at least 16 hex digits): e.g.
`native-android-x64-Linux-X64-flutter-3.50.2-<hash of pubspec>` keeps only its newest dependency state. Keys without
such a hash are left alone. Newest means most recently created, not most recently used: after a dependency change a
job still restores the older entry as its fallback (and an older pull request keeps using it), which would make the
older entry look newer than the one just saved for the current dependencies. Retired families, which no workflow
writes any more, go entirely: setup-java's Gradle caches (`setup-java-…`), replaced on 2026-12-20 by platform.yml's
own `gradle-caches-…` and `gradle-wrapper-…` (they were only a fallback during the switch).
Run with `--self-test` to check the selection (CI job `static-checks`).
"""
import json
import re
import sys

_HASH_SUFFIX = re.compile(r"-[0-9a-f]{16,}$")
_RETIRED = ("setup-java-",)


def family(key):
    """The key without its trailing content hash, or None if it has none."""
    stripped = _HASH_SUFFIX.sub("", key)
    return stripped if stripped != key else None


def outdated(caches):
    """Ids of every cache of a retired family or that isn't the newest of its family."""
    retired = [c["id"] for c in caches if c["key"].startswith(_RETIRED)]
    newest = {}
    for cache in caches:
        fam = family(cache["key"])
        if fam is None or cache["id"] in retired:
            continue
        best = newest.get(fam)
        if best is None or cache["createdAt"] > best["createdAt"]:
            newest[fam] = cache
    keep = {c["id"] for c in newest.values()}
    return [c["id"] for c in caches if c["id"] in retired or (family(c["key"]) is not None and c["id"] not in keep)]


def _self_test():
    caches = [
        {"id": 1, "key": "native-android-x64-Linux-X64-flutter-3.50.2-" + "a" * 64, "createdAt": "2026-12-10T01:00:00Z"},
        {"id": 2, "key": "native-android-x64-Linux-X64-flutter-3.50.2-" + "b" * 64, "createdAt": "2026-12-16T01:00:00Z"},
        {"id": 3, "key": "native-android-x64-Linux-X64-flutter-3.50.2-" + "c" * 64, "createdAt": "2026-12-12T01:00:00Z"},
        {"id": 4, "key": "flutter-pub-linux-stable-3.50.2-x64-" + "d" * 40 + "-" + "e" * 64, "createdAt": "2026-12-01T00:00:00Z"},
        {"id": 5, "key": "flutter-pub-linux-stable-3.50.2-x64-" + "d" * 40 + "-" + "f" * 64, "createdAt": "2026-12-02T00:00:00Z"},
        {"id": 6, "key": "setup-java-Linux-x64-gradle-" + "1" * 64, "createdAt": "2026-12-01T00:00:00Z"},
        {"id": 7, "key": "some-cache-without-hash", "createdAt": "2026-01-01T00:00:00Z"},
        {"id": 8, "key": "some-cache-without-hash", "createdAt": "2026-02-01T00:00:00Z"},
    ]
    assert family("setup-java-Linux-x64-gradle-" + "1" * 64) == "setup-java-Linux-x64-gradle"
    assert family("flutter-linux-stable-3.50.2-x64-" + "d" * 40) == "flutter-linux-stable-3.50.2-x64"
    assert family("short-abc123") is None
    got = sorted(outdated(caches))
    assert got == [1, 3, 4, 6], got
    assert outdated([]) == []
    # A retired family goes entirely, its newest entry and a wrapper entry included.
    retired = [
        {"id": 20, "key": "setup-java-Linux-x64-gradle-" + "2" * 64, "createdAt": "2026-12-17T00:00:00Z"},
        {"id": 21, "key": "setup-java-Linux-x64-gradle-wrapper-" + "3" * 64, "createdAt": "2026-12-14T00:00:00Z"},
        {"id": 22, "key": "gradle-caches-Linux-flutter-3.50.2-" + "4" * 64, "createdAt": "2026-12-20T00:00:00Z"},
    ]
    assert outdated(retired) == [20, 21], outdated(retired)
    # The older dependency state was restored as a fallback after the newer one was saved: still the older one goes.
    fallback = [
        {"id": 10, "key": "native-ios-sim-macOS-ARM64-flutter-3.50.2-" + "a" * 64, "createdAt": "2026-12-01T00:00:00Z",
         "lastAccessedAt": "2026-12-17T02:00:00Z"},
        {"id": 11, "key": "native-ios-sim-macOS-ARM64-flutter-3.50.2-" + "b" * 64, "createdAt": "2026-12-16T00:00:00Z",
         "lastAccessedAt": "2026-12-16T00:10:00Z"},
    ]
    assert outdated(fallback) == [10], outdated(fallback)
    print("prune_caches self-test passed")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        _self_test()
    else:
        for cache_id in outdated(json.load(sys.stdin)):
            print(cache_id)
