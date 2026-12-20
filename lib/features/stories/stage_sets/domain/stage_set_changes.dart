// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/script/script.dart'
    show Fill, GradientFill, SolidFill;

import 'stage_set.dart';

/// Whether screens [a] and [b] show the same (review C4: compared as values, not through the
/// storage codec): the same id, base, way in and placed figures in the same order with the same
/// fields.
bool sameScreen(StageScreen a, StageScreen b) =>
    a.id == b.id &&
    _sameBase(a.base, b.base) &&
    _sameWay(a.way, b.way) &&
    _sameList(a.figures, b.figures, _sameFigure);

/// Whether the screen lists [a] and [b] are the same, screen by screen ([sameScreen]): the dirty
/// check of an editor of stage sets.
bool sameScreens(List<StageScreen> a, List<StageScreen> b) =>
    _sameList(a, b, sameScreen);

/// The screens of [stored] that [edited] changes or drops (review C4): each stored screen, after
/// [living] (e.g. without the figures gone from the library, which is no change the family made),
/// whose screen of the same id in [edited] is missing or not the same. In stored order.
List<ScreenId> changedScreens(StageSet stored, StageSet edited,
    {StageScreen Function(StageScreen screen)? living}) {
  final now = {for (final s in edited.screens) s.id: s};
  bool kept(StageScreen s) => switch (now[s.id]) {
        final e? => sameScreen(e, living == null ? s : living(s)),
        null => false,
      };
  return [
    for (final s in stored.screens)
      if (!kept(s)) s.id,
  ];
}

bool _sameList<T>(List<T> a, List<T> b, bool Function(T, T) same) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!same(a[i], b[i])) return false;
  }
  return true;
}

bool _sameBase(ScreenBase a, ScreenBase b) => switch ((a, b)) {
      (PaperScreenBase(fill: final x), PaperScreenBase(fill: final y)) =>
        _sameFill(x, y),
      (PlateScreenBase(plate: final x), PlateScreenBase(plate: final y)) =>
        x == y,
      _ => false,
    };

bool _sameFill(Fill a, Fill b) => switch ((a, b)) {
      (SolidFill(argb: final x), SolidFill(argb: final y)) => x == y,
      (
        GradientFill(topArgb: final t1, bottomArgb: final b1),
        GradientFill(topArgb: final t2, bottomArgb: final b2)
      ) =>
        t1 == t2 && b1 == b2,
      _ => false,
    };

bool _sameWay(ScreenWay? a, ScreenWay? b) {
  if (a == null || b == null) return a == null && b == null;
  return a.toward == b.toward &&
      a.loopScreens == b.loopScreens &&
      _sameList(a.loop, b.loop, _sameBase);
}

bool _sameFigure(PlacedFigure a, PlacedFigure b) =>
    a.id == b.id &&
    a.figure == b.figure &&
    a.x == b.x &&
    a.y == b.y &&
    a.scale == b.scale &&
    a.facing == b.facing &&
    a.role == b.role &&
    a.makesSounds == b.makesSounds &&
    a.name == b.name &&
    a.description == b.description &&
    _sameList(a.tags, b.tags, (x, y) => x == y);
