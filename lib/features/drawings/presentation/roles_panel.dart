// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/figure.dart';
import 'review_canvas.dart';
import 'review_controller.dart';
import 'role_tiles.dart';

/// The selected figure's details: "What is it in a story?" with its suggested role as three
/// big tiles (ADR-0011: input for the AI, stories may still use it differently; a guessed role
/// is marked "guessed" until the family chooses), "can speak" for actors, an optional name and
/// the facing.
class RolesPanel extends StatefulWidget {
  const RolesPanel({super.key, required this.controller, this.showRole = true});

  final ReviewController controller;

  /// Whether the heading, hint and role tiles are shown here; false in the phone sheet, where
  /// the role row above the tools shows them.
  final bool showRole;

  @override
  State<RolesPanel> createState() => _RolesPanelState();
}

class _RolesPanelState extends State<RolesPanel> {
  final _name = TextEditingController();
  int? _nameKey;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Edits only count while editing: during refine, find again or save the panel is inert,
    // so nothing typed or tapped is lost.
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => IgnorePointer(
        ignoring: widget.controller.phase != ReviewPhase.editing,
        child: _build(context),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final figure = controller.session?.selectedFigure;
    final theme = Theme.of(context);
    if (figure == null) {
      _nameKey = null;
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(l10n.rolesNone,
            key: const ValueKey('rolesNone'),
            style: theme.textTheme.titleMedium),
      );
    }
    // Keep the field's text (and cursor) while typing; reset it for another figure or after
    // an undo changed the name.
    if (_nameKey != figure.key || _name.text != figure.name) {
      _name.text = figure.name;
      _nameKey = figure.key;
    }
    final key = figure.key;
    return SingleChildScrollView(
      key: const ValueKey('rolesPanel'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 10, backgroundColor: reviewColorOf(key)),
              if (widget.showRole) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(l10n.rolesHeading,
                      key: const ValueKey('rolesHeading'),
                      style: theme.textTheme.titleMedium),
                ),
                if (figure.roleGuessed) const RoleGuessedChip(),
              ],
            ],
          ),
          if (widget.showRole) ...[
            const SizedBox(height: 4),
            Text(l10n.rolesHint,
                key: const ValueKey('rolesHint'),
                style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            RoleTiles(
              role: figure.role,
              onChanged: (role) => controller.setRole(key, role),
            ),
          ],
          if (figure.role == SuggestedRole.actor)
            SwitchListTile(
              key: const ValueKey('speaks'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              minTileHeight: 56,
              title: Text(l10n.rolesCanSpeak),
              secondary: const Icon(Icons.record_voice_over),
              value: figure.speaks,
              onChanged: (value) => controller.setSpeaks(key, value),
            ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('figureName'),
            controller: _name,
            maxLength: FigureLimits.maxNameLength,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: l10n.rolesName,
              border: const OutlineInputBorder(),
            ),
            onChanged: (value) => controller.setName(key, value),
          ),
          const SizedBox(height: 8),
          Text(l10n.rolesFacing, style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          SegmentedButton<FigureFacing>(
            segments: [
              ButtonSegment(
                value: FigureFacing.left,
                icon: const Icon(Icons.arrow_back),
                label: Text(l10n.rolesFacingLeft,
                    key: const ValueKey('facing-left')),
              ),
              ButtonSegment(
                value: FigureFacing.right,
                icon: const Icon(Icons.arrow_forward),
                label: Text(l10n.rolesFacingRight,
                    key: const ValueKey('facing-right')),
              ),
            ],
            selected: {figure.facing},
            showSelectedIcon: false,
            style: const ButtonStyle(
                minimumSize: WidgetStatePropertyAll(Size(0, 56))),
            onSelectionChanged: (value) =>
                controller.setFacing(key, value.single),
          ),
        ],
      ),
    );
  }
}

/// Marks a role the app guessed and the family hasn't chosen yet.
class RoleGuessedChip extends StatelessWidget {
  const RoleGuessedChip({super.key});

  @override
  Widget build(BuildContext context) => Chip(
        key: const ValueKey('roleGuessed'),
        avatar: const Icon(Icons.auto_awesome, size: 18),
        label: Text(AppLocalizations.of(context).rolesGuessed),
        visualDensity: VisualDensity.compact,
      );
}
