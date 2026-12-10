// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/figure.dart';

/// The icon of a suggested role (library, review, composer).
IconData roleIcon(SuggestedRole role) => switch (role) {
      SuggestedRole.actor => Icons.emoji_people,
      SuggestedRole.prop => Icons.toys,
      SuggestedRole.scenery => Icons.park,
    };

/// The label of a suggested role: actor, prop, background element.
String roleLabel(AppLocalizations l10n, SuggestedRole role) => switch (role) {
      SuggestedRole.actor => l10n.rolesActor,
      SuggestedRole.prop => l10n.rolesProp,
      SuggestedRole.scenery => l10n.rolesScenery,
    };

/// The suggested roles as a row of big tiles, one per [SuggestedRole] value (a later value, such
/// as a movable part of the background, adds a tile). Tile keys are `<keyPrefix><role name>`.
class RoleTiles extends StatelessWidget {
  const RoleTiles({
    super.key,
    required this.role,
    required this.onChanged,
    this.keyPrefix = 'role-',
    this.compact = false,
  });

  /// The selected role.
  final SuggestedRole role;

  final ValueChanged<SuggestedRole> onChanged;

  final String keyPrefix;

  /// Icon and label side by side in a lower tile (the phone row above the tools).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        for (final value in SuggestedRole.values)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _RoleTile(
                key: ValueKey('$keyPrefix${value.name}'),
                icon: roleIcon(value),
                label: roleLabel(l10n, value),
                selected: role == value,
                compact: compact,
                onPressed: () => onChanged(value),
              ),
            ),
          ),
      ],
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final iconWidget = Icon(icon,
        size: compact ? 28 : 36,
        color: selected ? colors.onPrimaryContainer : colors.onSurfaceVariant);
    final text = Text(label,
        textAlign: TextAlign.center,
        maxLines: compact ? 1 : 2,
        overflow: TextOverflow.ellipsis);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? colors.primaryContainer : colors.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
              color: selected ? colors.primary : Colors.transparent, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 56 : 84),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: compact
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        iconWidget,
                        const SizedBox(width: 4),
                        Flexible(child: text),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [iconWidget, const SizedBox(height: 4), text],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
