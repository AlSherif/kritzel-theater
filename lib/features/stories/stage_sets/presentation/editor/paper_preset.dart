// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/script/script.dart';

import '../../../../../core/l10n/app_localizations.dart';

/// The paper fills offered for a stage set's base.
enum PaperPreset {
  paper(Fill.paper),
  sky(GradientFill(topArgb: 0xFF7EC8F2, bottomArgb: 0xFFE8F6FF)),
  night(GradientFill(topArgb: 0xFF0E1A3A, bottomArgb: 0xFF2E3F72)),
  grass(GradientFill(topArgb: 0xFFBFE6FF, bottomArgb: 0xFF7DBE5A)),
  sand(GradientFill(topArgb: 0xFFBFE6FF, bottomArgb: 0xFFE9CF8E));

  const PaperPreset(this.fill);

  final Fill fill;

  String label(AppLocalizations l10n) => switch (this) {
        paper => l10n.fillPaper,
        sky => l10n.fillSky,
        night => l10n.fillNight,
        grass => l10n.fillGrass,
        sand => l10n.fillSand,
      };

  bool matches(Fill other) => switch ((fill, other)) {
        (SolidFill(argb: final a), SolidFill(argb: final b)) => a == b,
        (
          GradientFill(topArgb: final t1, bottomArgb: final b1),
          GradientFill(topArgb: final t2, bottomArgb: final b2)
        ) =>
          t1 == t2 && b1 == b2,
        _ => false,
      };
}
