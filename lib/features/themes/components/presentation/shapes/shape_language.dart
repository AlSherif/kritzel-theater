// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';

import '../specs.dart';

/// A theme's shape language (plan theme-components, T2; design system section 3): how its
/// actions, surfaces, tabs and marks are shaped. One implementation per value of the theme
/// definitions' `shapes`: paper strips (Zeichenblock), book pages (Bilderbuch), neon marks
/// (Nachtmarker). The widgets it returns are whole: tappable, announced, at least 48 points
/// (64 for a primary action), and they read the look from the scope.
abstract interface class ShapeLanguage {
  /// The primary action: a torn paper strip, a tab, a written neon label without a box.
  Widget primaryAction(ActionSpec spec);

  /// The secondary action: a smaller strip, a flap, a drawn mark with a word.
  Widget secondaryAction(ActionSpec spec);

  /// A small action in a bar (the filter and sort buttons): a small strip, a tab at the bar's
  /// end, a written word with a mark. With [compact] it is the icon alone, the label kept for
  /// the screen reader. A [badge] sits on its corner.
  Widget smallAction(ActionSpec spec, {bool compact = false, Widget? badge});

  /// A surface behind [child]: paper laid on top, a fold-out page, a dark panel with a neon
  /// line.
  Widget surface(SurfaceKind kind, Widget child);

  /// One tab: a paper tab, a book tab or a neon word. [index] picks its colour; with a
  /// vertical [axis] it sits in a side rail.
  Widget tab(
    TabSpec spec, {
    required int index,
    required bool selected,
    required VoidCallback onTap,
    Axis axis = Axis.horizontal,
  });

  /// A filter in use: a scrap of tape with a drawn ×, a bookmark ribbon, an underlined neon
  /// word. [removeLabel] is what the screen reader says ("Remove filter …").
  Widget filterMark(
      {required String label,
      required String removeLabel,
      required VoidCallback onRemove});

  /// The width an action of [spec]'s rank (or, with [small], a small action) wants on one
  /// line, for the caller that decides between one row and one column.
  double actionWidth(BuildContext context, ActionSpec spec,
      {bool small = false});

  /// Whether the search field has a drawn underline under a field without a box (else the
  /// Material theme's rounded field).
  bool get drawnUnderline;
}
