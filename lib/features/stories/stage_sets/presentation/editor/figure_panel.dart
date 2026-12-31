// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/app_localizations.dart';
import '../../domain/stage_set.dart';

/// The selected placed figure: its role, "speaks / makes sounds", name, description and tags.
class StageSetFigurePanel extends StatefulWidget {
  const StageSetFigurePanel({
    super.key,
    required this.figure,
    required this.suggestions,
    required this.onChanged,
    this.onNotAFigure,
  });

  /// "Not a figure": puts the library figure back into its picture (the one way everywhere,
  /// `putFigureBack`). Null: not offered (a plate, a figure that is gone).
  final VoidCallback? onNotAFigure;

  final PlacedFigure figure;
  final List<TagCount> suggestions;
  final void Function(PlacedFigure Function(PlacedFigure f) change) onChanged;

  @override
  State<StageSetFigurePanel> createState() => _StageSetFigurePanelState();
}

class _StageSetFigurePanelState extends State<StageSetFigurePanel> {
  late final _name = TextEditingController(text: widget.figure.name ?? '');
  late final _description =
      TextEditingController(text: widget.figure.description ?? '');

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final figure = widget.figure;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            for (final (role, icon, label) in [
              (StageRole.fixed, KIcons.roleFixed, l10n.stageRoleFixed),
              (StageRole.movable, KIcons.roleMovable, l10n.stageRoleMovable),
              (StageRole.actor, KIcons.roleActor, l10n.stageRoleActor),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: LookChoiceTile(
                    key: ValueKey('stageRole-${role.name}'),
                    icon: icon,
                    label: label,
                    selected: figure.role == role,
                    compact: false,
                    onPressed: () => widget.onChanged((f) => f.withRole(role)),
                  ),
                ),
              ),
          ]),
          SwitchListTile(
            key: const ValueKey('stageSetMakesSounds'),
            contentPadding: EdgeInsets.zero,
            minTileHeight: 56,
            title: Text(l10n.stageSetMakesSounds),
            value: figure.makesSounds,
            onChanged: (on) =>
                widget.onChanged((f) => f.withChanges(makesSounds: on)),
          ),
          TextField(
            key: const ValueKey('stageSetFigureName'),
            controller: _name,
            maxLength: typedStageTextLimit(
                StageSetLimits.maxTypedNameLength, widget.figure.name),
            decoration: InputDecoration(labelText: l10n.stageSetFigureName),
            onChanged: (text) =>
                widget.onChanged((f) => f.withChanges(name: text)),
          ),
          TextField(
            key: const ValueKey('stageSetFigureDescription'),
            controller: _description,
            maxLength: StageSetLimits.maxDescriptionLength,
            minLines: 1,
            maxLines: 3,
            decoration:
                InputDecoration(labelText: l10n.stageSetFigureDescription),
            onChanged: (text) =>
                widget.onChanged((f) => f.withChanges(description: text)),
          ),
          if (widget.onNotAFigure case final notAFigure?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: KritzelButton(
                key: const ValueKey('stageSetNotAFigure'),
                rank: ActionRank.secondary,
                onPressed: notAFigure,
                icon: KIcons.figureNotAFigure,
                label: l10n.notAFigure,
              ),
            ),
          TagEditor(
            key: const ValueKey('stageSetFigureTags'),
            tags: figure.tags,
            suggestions: widget.suggestions,
            onChanged: (tags) async {
              final changed = figure.withChanges(tags: tags);
              widget.onChanged((f) => f.withChanges(tags: tags));
              return changed.tags;
            },
          ),
        ],
      ),
    );
  }
}
