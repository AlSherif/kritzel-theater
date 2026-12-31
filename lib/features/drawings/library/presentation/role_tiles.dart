// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/figure.dart';

/// The icon of a default role (library, figure sheet; the stage set editor uses the same).
IconId roleIcon(DefaultRole role) => switch (role) {
      DefaultRole.fixed => KIcons.roleFixed,
      DefaultRole.movable => KIcons.roleMovable,
      DefaultRole.actor => KIcons.roleActor,
    };

/// The label of a default role: the stage set editor's words (fixed, movable, actor).
String roleLabel(AppLocalizations l10n, DefaultRole role) => switch (role) {
      DefaultRole.fixed => l10n.stageRoleFixed,
      DefaultRole.movable => l10n.stageRoleMovable,
      DefaultRole.actor => l10n.stageRoleActor,
    };

/// The default roles as a row of big tiles, one per [DefaultRole] value. Tile keys are
/// `defaultRole-<role name>`.
class DefaultRoleTiles extends StatelessWidget {
  const DefaultRoleTiles({
    super.key,
    required this.role,
    required this.onChanged,
  });

  /// The selected role.
  final DefaultRole role;

  final ValueChanged<DefaultRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        for (final value in DefaultRole.values)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: LookChoiceTile(
                key: ValueKey('defaultRole-${value.name}'),
                icon: roleIcon(value),
                label: roleLabel(l10n, value),
                selected: role == value,
                compact: false,
                onPressed: () => onChanged(value),
              ),
            ),
          ),
      ],
    );
  }
}

/// A big selectable tile in the look (plan design-home-library): the look's drawn icon over a
/// label, as a `DrawnTile`; the chosen one carries the done mark and is announced as chosen.
/// For the default roles and a figure's view on the figure's page.
class LookChoiceTile extends StatelessWidget {
  const LookChoiceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    required this.onPressed,
  });

  final IconId icon;
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // The look's tile, as high as its row needs: an icon over a label; the chosen one
    // carries the done mark and is announced as chosen.
    // Room for the icon and two lines of the label, which grow with the screen and the
    // family's text size.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6) *
        componentScaleOf(context).clamp(1.0, 1.4);
    return SizedBox(
      height: (compact ? 68 : 100) * scale,
      child: DrawnTile(
          label: label, icon: icon, selected: selected, onTap: onPressed),
    );
  }
}
