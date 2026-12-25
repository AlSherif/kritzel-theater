#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check that an F-Droid APK carries no Google proprietary classes (plan build-flavours, fdroid/README.md).

    python3 scripts/check_fdroid_apk.py build/app/outputs/flutter-apk/app-fdroid-debug.apk
    python3 scripts/check_fdroid_apk.py --self-test

Reads every classes*.dex in the APK and fails (exit 1) when one defines a class under com/google/android/gms (Play
Services), com/google/android/play (Play Core, Play Integrity), com/android/billingclient (Play Billing) or
com/google/firebase. Only classes the APK defines count: Flutter's embedding refers to Play Core classes for deferred
components without carrying them, and a reference alone ships no code. Prints how many classes it read and, on a
failure, the forbidden packages with a sample class each. Python 3, standard library only (no Android SDK tool
needed).
"""
import argparse
import struct
import sys
import tempfile
import zipfile
from pathlib import Path

FORBIDDEN = ("com/google/android/gms/", "com/google/android/play/", "com/android/billingclient/",
             "com/google/firebase/")


def uleb128(data, offset):
    """(value, next offset) of the unsigned LEB128 number at [offset]."""
    value = shift = 0
    while True:
        byte = data[offset]
        offset += 1
        value |= (byte & 0x7F) << shift
        if byte < 0x80:
            return value, offset
        shift += 7


def defined_classes(dex):
    """The descriptors (e.g. `Lcom/example/A;`) of the classes a dex file defines."""
    if dex[:4] != b"dex\n":
        raise ValueError("not a dex file")
    string_ids_size, string_ids_off, type_ids_size, type_ids_off = struct.unpack_from("<4I", dex, 0x38)
    class_defs_size, class_defs_off = struct.unpack_from("<2I", dex, 0x60)

    def string(index):
        (data_off,) = struct.unpack_from("<I", dex, string_ids_off + 4 * index)
        _, start = uleb128(dex, data_off)
        end = dex.index(b"\0", start)
        return dex[start:end].decode("utf-8", errors="replace")

    out = []
    for i in range(class_defs_size):
        (type_index,) = struct.unpack_from("<I", dex, class_defs_off + 32 * i)
        if type_index >= type_ids_size:
            raise ValueError("class definition names an unknown type")
        (descriptor_index,) = struct.unpack_from("<I", dex, type_ids_off + 4 * type_index)
        if descriptor_index >= string_ids_size:
            raise ValueError("type names an unknown string")
        out.append(string(descriptor_index))
    return out


def forbidden_classes(apk):
    """(number of classes read, {forbidden prefix: [descriptors]}) for [apk]."""
    found, total, dex_files = {}, 0, 0
    with zipfile.ZipFile(apk) as archive:
        for name in archive.namelist():
            if not (name.startswith("classes") and name.endswith(".dex")) or "/" in name:
                continue
            dex_files += 1
            for descriptor in defined_classes(archive.read(name)):
                total += 1
                path = descriptor[1:] if descriptor.startswith("L") else descriptor
                for prefix in FORBIDDEN:
                    if path.startswith(prefix):
                        found.setdefault(prefix, []).append(descriptor)
    if dex_files == 0:
        raise ValueError("no classes*.dex in the APK")
    return total, found


def run(apk, quiet=False):
    try:
        total, found = forbidden_classes(apk)
    except (ValueError, zipfile.BadZipFile, struct.error, IndexError) as error:
        print(f"{apk}: can't read its classes ({error})")
        return 2
    if not quiet:
        for prefix, classes in sorted(found.items()):
            print(f"FORBIDDEN {prefix}: {len(classes)} class(es), e.g. {classes[0]}")
        print(f"{apk}: {total} classes read, "
              + ("no Google proprietary classes" if not found else f"{sum(map(len, found.values()))} forbidden"))
    return 1 if found else 0


def dex_with(descriptors):
    """A minimal dex file that defines the classes [descriptors] (enough for [defined_classes])."""
    header_size = 0x70
    strings = sorted(descriptors)
    string_ids_off = header_size
    type_ids_off = string_ids_off + 4 * len(strings)
    class_defs_off = type_ids_off + 4 * len(strings)
    data_off = class_defs_off + 32 * len(strings)
    data, string_offsets = b"", []
    for s in strings:
        string_offsets.append(data_off + len(data))
        encoded = s.encode("utf-8")
        data += bytes([len(encoded)]) + encoded + b"\0"
    header = bytearray(header_size)
    header[:8] = b"dex\n035\0"
    struct.pack_into("<4I", header, 0x38, len(strings), string_ids_off, len(strings), type_ids_off)
    struct.pack_into("<2I", header, 0x60, len(strings), class_defs_off)
    body = b"".join(struct.pack("<I", o) for o in string_offsets)
    body += b"".join(struct.pack("<I", i) for i in range(len(strings)))
    body += b"".join(struct.pack("<I", i) + bytes(28) for i in range(len(strings)))
    return bytes(header) + body + data


def self_test():
    ok = True
    with tempfile.TemporaryDirectory() as tmp:
        def apk(name, dexes):
            path = Path(tmp) / name
            with zipfile.ZipFile(path, "w") as archive:
                for entry, classes in dexes.items():
                    archive.writestr(entry, dex_with(classes))
                archive.writestr("AndroidManifest.xml", b"")
            return path

        clean = ["Lio/flutter/embedding/engine/FlutterEngine;", "Lapp/kritzeltheater/kritzel_theater/MainActivity;",
                 "Lcom/google/crypto/tink/Aead;"]
        cases = [
            ("clean.apk", {"classes.dex": clean, "classes2.dex": ["Landroidx/core/A;"]}, 0),
            ("billing.apk", {"classes.dex": clean, "classes2.dex": ["Lcom/android/billingclient/api/BillingClient;"]},
             1),
            ("integrity.apk", {"classes.dex": clean + ["Lcom/google/android/play/core/integrity/IntegrityManager;"]},
             1),
            ("gms.apk", {"classes.dex": ["Lcom/google/android/gms/common/GoogleApiAvailability;"]}, 1),
            ("firebase.apk", {"classes.dex": ["Lcom/google/firebase/FirebaseApp;"]}, 1),
            ("near-miss.apk", {"classes.dex": ["Lcom/google/android/gmsx/A;", "Lcom/google/android/playful/B;"]}, 0),
            ("no-dex.apk", {}, 2),
        ]
        for name, dexes, expected in cases:
            got = run(apk(name, dexes), quiet=True)
            good = got == expected
            ok &= good
            print(f"self-test {name}: exit {got} (expected {expected}) {'ok' if good else 'WRONG'}")
    print("self-test passed" if ok else "self-test FAILED")
    return 0 if ok else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("apk", nargs="?", help="the F-Droid APK")
    parser.add_argument("--self-test", action="store_true", help="check the checker on synthetic APKs")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if not args.apk:
        parser.error("name an APK or use --self-test")
    if not Path(args.apk).is_file():
        parser.error(f"{args.apk}: no such file")
    return run(args.apk)


if __name__ == "__main__":
    sys.exit(main())
