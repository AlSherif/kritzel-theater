// SPDX-License-Identifier: AGPL-3.0-or-later

/// True only in a developer build: built with the define `KRITZEL_DEV` set to `true` (debug,
/// profile or release; `scripts/dev_build.py` adds it;
/// plan ai-wishes-and-test-stories, ADR-0029). Store builds never set it
/// (test/architecture/developer_build_guard_test.dart). A compile-time constant, so a build
/// without the define drops everything only `if (kritzelDev)` reaches. Only the composition root
/// knows developer builds: no module reads it.
const bool kritzelDev = bool.fromEnvironment('KRITZEL_DEV');
