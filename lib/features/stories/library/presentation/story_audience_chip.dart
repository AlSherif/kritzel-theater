// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/story_audience.dart';

/// The short label of [audience] on its chip, and the full one, the name of its choice in "Who
/// are the stories for?" (plan audience-setting, Decision 9; plan story-audiences); an audience this version doesn't know is "Unknown audience" (ADR-0026: kept, shown).
(String short, String full) audienceLabels(
        AppLocalizations l10n, StoryAudience audience) =>
    switch (audience) {
      StoryAudience.little => (l10n.audienceChipLittle, l10n.audienceLittle),
      StoryAudience.child => (l10n.audienceChipChild, l10n.audienceChild),
      StoryAudience.teen => (l10n.audienceChipTeen, l10n.audienceTeen),
      StoryAudience.adult => (l10n.audienceChipAdult, l10n.audienceAdult),
      _ => (l10n.audienceUnknown, l10n.audienceUnknown),
    };

/// Who a story was written for, as a small chip (owner, 2026-12-21: "All stories must be marked
/// with their intended audience"): on the Stories tab's cards, in the versions sheet and in the
/// review. The screen reader and the tooltip say the full label ("For kids").
class StoryAudienceChip extends StatelessWidget {
  const StoryAudienceChip(this.audience, {super.key});

  final StoryAudience audience;

  // The four audiences get marks of their own in plan audience-icons-logos; until then the
  // look's three (little, kids, grown) and the general audience mark for a teenager's story.
  static IconId _icon(StoryAudience audience) => switch (audience) {
        StoryAudience.little => KIcons.forLittle,
        StoryAudience.child => KIcons.forKids,
        StoryAudience.teen => KIcons.audience,
        StoryAudience.adult => KIcons.forGrown,
        _ => KIcons.help,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (short, full) = audienceLabels(l10n, audience);
    return Tooltip(
      message: full,
      child: Semantics(
        label: full,
        excludeSemantics: true,
        child: Chip(
          avatar: DrawnIcon(_icon(audience), size: 22),
          label: Text(short),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}
