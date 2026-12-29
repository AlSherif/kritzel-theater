// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';

import '../domain/icon_id.dart';

// The plain values the components take (plan theme-components, Decision 10): ids, labels,
// counts and callbacks. They know no module and no query.

/// How much an action counts: the theme's primary shape (a torn strip, a tab, a neon label) or
/// the smaller secondary one.
enum ActionRank { primary, secondary }

/// One action: its label, an icon, what happens, and the key tests find it by.
@immutable
final class ActionSpec {
  const ActionSpec({
    required this.label,
    this.icon,
    required this.onPressed,
    this.rank = ActionRank.primary,
    this.key,
    this.semanticLabel,
  });

  final String label;

  /// What the screen reader says instead of the label (a filter button with its count).
  final String? semanticLabel;
  final IconId? icon;

  /// Null: the action is shown but can't be taken.
  final VoidCallback? onPressed;
  final ActionRank rank;
  final Key? key;
}

/// One tab: its label, an icon and a count (shown as a badge when it is not null).
@immutable
final class TabSpec {
  const TabSpec({required this.label, this.icon, this.count, this.key});

  final String label;
  final IconId? icon;
  final int? count;
  final Key? key;
}

/// One choice in a list: a search target, a filter value, a grouping, a sort key.
@immutable
final class ChoiceSpec {
  const ChoiceSpec({
    required this.id,
    required this.label,
    this.selected = false,
    this.count,
    this.icon,
  });

  final String id, label;
  final bool selected;

  /// How many things the choice matches, when the owner knows.
  final int? count;
  final IconId? icon;
}

/// One group of filter values (a tag list, a kind, a role).
@immutable
final class FilterGroupSpec {
  const FilterGroupSpec({
    required this.id,
    required this.label,
    required this.choices,
  });

  final String id, label;
  final List<ChoiceSpec> choices;
}

/// What a step of a chain is doing (one tap, "Made together"). Not `StepState`: Material's
/// stepper has that name, and screens import both.
enum StepStatus { waiting, running, done, alreadyThere, partly, failed, open }

/// The sizes of written text: a screen's heading, a section's title, a button's label and a
/// small label. In points at text scale 1 on a phone.
enum WrittenSize {
  heading(34),
  title(28),
  label(26),
  small(21);

  const WrittenSize(this.points);
  final double points;
}

/// The kinds of surface a theme shapes.
enum SurfaceKind { sheet, dialog, card, note }

/// How a figure sits outside the theater (design system section 3).
enum CutOutEdge { shadow, shadowAndRim, stickerEdge }

/// The tone of a caption: the look's own plate by day, the dark plate with light text in a
/// night or pitch-black scene (plan design-settings-theater decides which).
enum CaptionTone { day, night }
