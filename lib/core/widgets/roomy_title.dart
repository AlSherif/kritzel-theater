// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// Below this width an app bar with several actions leaves its title almost no room ("Fig…"
/// on a phone in portrait, usability review U6).
const narrowAppBarWidth = 600.0;

/// The title and bottom for an [AppBar] whose actions take much of its width: on a narrow
/// screen the title (and the optional [subtitle] under it) gets a row of its own under the
/// actions, else it stays in the bar. Either way each line shrinks to fit rather than being
/// cut off. A [trailing] widget (e.g. a screen's spoken-hint button, at most 48 high) follows the
/// title on its row, so it takes no room from the actions.
({Widget? title, PreferredSizeWidget? bottom}) roomyTitle(
    BuildContext context, Widget title,
    {Widget? subtitle, Widget? trailing}) {
  final Widget lines = _Lines(title, subtitle);
  final Widget row = trailing == null
      ? lines
      : Row(children: [Flexible(child: lines), trailing]);
  if (MediaQuery.sizeOf(context).width >= narrowAppBarWidth) {
    return (title: row, bottom: null);
  }
  // The row grows with the text size, so two lines still fit at text scale 2.0.
  final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
  final height = (subtitle == null ? 44 : 64) * scale;
  return (
    title: null,
    bottom: _TitleRow(row,
        height: trailing == null || height >= 56 ? height : 56,
        // The button's own inner space ends the row.
        endPadding: trailing == null ? 16 : 0),
  );
}

class _Lines extends StatelessWidget {
  const _Lines(this.title, this.subtitle);

  final Widget title;
  final Widget? subtitle;

  @override
  Widget build(BuildContext context) {
    Widget fit(Widget child) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: child,
        );
    final first =
        KeyedSubtree(key: const ValueKey('roomyTitle'), child: fit(title));
    final second = subtitle;
    if (second == null) return first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        first,
        DefaultTextStyle.merge(
            style: Theme.of(context).textTheme.bodyMedium, child: fit(second)),
      ],
    );
  }
}

class _TitleRow extends StatelessWidget implements PreferredSizeWidget {
  const _TitleRow(this.child, {required this.height, required this.endPadding});

  final Widget child;
  final double height;
  final double endPadding;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: preferredSize.height,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(16, 0, endPadding, 8),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: DefaultTextStyle(
            style:
                theme.appBarTheme.titleTextStyle ?? theme.textTheme.titleLarge!,
            child: child,
          ),
        ),
      ),
    );
  }
}
