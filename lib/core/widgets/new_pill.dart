// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// Lays the small "New" mark over the top left corner of [child] while [show]: a library tile
/// of a thing made in this app run that was not opened yet (plan item-pages-and-links,
/// Decision 8). The mark takes no room and no taps; [child] keeps its size.
class NewPill extends StatelessWidget {
  const NewPill({super.key, required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!show) return child;
    final theme = Theme.of(context);
    return Stack(fit: StackFit.passthrough, children: [
      child,
      PositionedDirectional(
        top: 6,
        start: 6,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
                color: theme.colorScheme.tertiary,
                borderRadius: BorderRadius.circular(10)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Text(AppLocalizations.of(context).newMark,
                  key: const ValueKey('newMark'),
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: theme.colorScheme.onTertiary)),
            ),
          ),
        ),
      ),
    ]);
  }
}
