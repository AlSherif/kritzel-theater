// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/app_localizations.dart';
import '../../domain/stage_set.dart';
import '../background_figures.dart';
import 'paper_preset.dart';

/// The current screen's base: a paper fill ([PaperPreset]) or a background plate among
/// [plates], and "Change what stays" for a [changeable] plate made from an image.
class StageSetBasePicker extends StatelessWidget {
  const StageSetBasePicker({
    super.key,
    required this.base,
    required this.plates,
    required this.changeable,
    required this.busy,
    required this.onPaper,
    required this.onPlate,
    required this.onChangeWhatStays,
  });

  final ScreenBase base;

  /// The figures offered as backgrounds (the editor's figures; [BackgroundFigures] shows the
  /// plates among them).
  final List<Figure> plates;

  /// The plate base's figure when "Change what stays" applies to it.
  final Figure? changeable;

  /// A plate is being changed or the stage set saved: "Change what stays" waits.
  final bool busy;
  final ValueChanged<Fill> onPaper;
  final ValueChanged<Figure> onPlate;
  final ValueChanged<Figure> onChangeWhatStays;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final base = this.base;
    final changeable = this.changeable;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final preset in PaperPreset.values)
            ChoiceChip(
              key: ValueKey('stageSetPaper-${preset.name}'),
              label: Text(preset.label(l10n)),
              selected: base is PaperScreenBase && preset.matches(base.fill),
              onSelected: (_) => onPaper(preset.fill),
            ),
        ]),
        const SizedBox(height: 8),
        if (changeable != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              key: const ValueKey('stageSetChangeWhatStays'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: busy ? null : () => onChangeWhatStays(changeable),
              icon: const Icon(Icons.content_cut),
              label: Text(l10n.stageSetChangeWhatStays),
            ),
          ),
        if (plates.isNotEmpty)
          BackgroundFigures(
            listKey: const ValueKey('stageSetPlates'),
            figures: plates,
            chosen: base is PlateScreenBase ? FigureId(base.plate.id) : null,
            onChoose: onPlate,
          ),
      ],
    );
  }
}
