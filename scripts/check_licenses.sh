#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Fails when a shipped dependency (direct or transitive) has a licence outside the allowlist.
# GPL, LGPL and AGPL are left out on purpose (MPL-2.0 is file-level copyleft and fine): they would block App Store
# builds and dual licensing (CLA, ADR-0001). Needs very_good_cli:
#   dart pub global activate very_good_cli
set -euo pipefail
ALLOWED="MIT,BSD-2-Clause,BSD-3-Clause,Apache-2.0,MPL-2.0,Zlib,ISC"
for type in direct-main transitive; do
  very_good packages check licenses --dependency-type="$type" --allowed="$ALLOWED"
done
