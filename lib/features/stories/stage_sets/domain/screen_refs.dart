// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/script/script.dart';

import 'stage_set.dart';

/// A story's reference to [screen] of the stage set [set] (ADR-0022): `<stageSetId>/<screenId>`.
/// The script part and the theater never read it; only `stories/library` does ([screenOfRef]).
ScreenRef screenRefOf(StageSetId set, ScreenId screen) =>
    ScreenRef('${set.value}/${screen.value}');

/// The stage set and screen [ref] names; null if it is not of the form [screenRefOf] writes.
({StageSetId set, ScreenId screen})? screenOfRef(ScreenRef ref) {
  final parts = ref.id.split('/');
  if (parts.length != 2 || parts.any((p) => p.isEmpty)) return null;
  return (set: StageSetId(parts[0]), screen: ScreenId(parts[1]));
}
