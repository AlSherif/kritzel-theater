// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/figure.dart';
import 'review_canvas.dart';
import 'review_controller.dart';

/// The role of the selected figure: kind (actor, prop, background element) as three big
/// toggles, "can speak" for actors, an optional name and the facing. A guessed kind is marked
/// "suggested" until the family chooses.
class RolesPanel extends StatefulWidget {
  const RolesPanel({super.key, required this.controller});

  final ReviewController controller;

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
              const Spacer(),
              if (figure.kindSuggested)
                Chip(
                  key: const ValueKey('kindSuggested'),
                  avatar: const Icon(Icons.auto_awesome, size: 18),
                  label: Text(l10n.rolesSuggested),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (kind, icon, label) in [
                (FigureKind.character, Icons.emoji_people, l10n.rolesActor),
                (FigureKind.prop, Icons.toys, l10n.rolesProp),
                (FigureKind.scenery, Icons.park, l10n.rolesScenery),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: _KindButton(
                      key: ValueKey('kind-${kind.name}'),
                      icon: icon,
                      label: label,
                      selected: figure.kind == kind,
                      onPressed: () => controller.setKind(key, kind),
                    ),
                  ),
                ),
            ],
          ),
          if (figure.kind == FigureKind.character)
            SwitchListTile(
              key: const ValueKey('canSpeak'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              minTileHeight: 56,
              title: Text(l10n.rolesCanSpeak),
              secondary: const Icon(Icons.record_voice_over),
              value: figure.speaks,
              onChanged: (value) => controller.setCanSpeak(key, value),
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

class _KindButton extends StatelessWidget {
  const _KindButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
            constraints: const BoxConstraints(minHeight: 84),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon,
                      size: 36,
                      color: selected
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant),
                  const SizedBox(height: 4),
                  Text(label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
