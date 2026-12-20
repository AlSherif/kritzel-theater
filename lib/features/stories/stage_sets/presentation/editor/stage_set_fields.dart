// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/app_localizations.dart';
import '../../../../../core/widgets/field_row.dart';
import '../../domain/stage_set.dart';

/// The undo and redo of one field (null: not offered).
typedef FieldUndo = ({VoidCallback? undo, VoidCallback? redo});

/// The stage set's own fields: the title and the setting and, for a stored stage set
/// ([describe] set), the AI's rows: the description and the AI's tags, each with an undo while
/// it is the AI's, and "Let the AI describe this stage set".
class StageSetFields extends StatelessWidget {
  const StageSetFields({
    super.key,
    this.titleRowKey,
    required this.title,
    required this.setting,
    required this.initialTitle,
    required this.initialSetting,
    required this.titleUndo,
    required this.settingUndo,
    this.describe,
  });

  /// The key of the title's row (the editor scrolls to it to show the described fields).
  final Key? titleRowKey;
  final TextEditingController title;
  final TextEditingController setting;

  /// The texts as first shown: a longer stored text keeps its length limit.
  final String initialTitle;
  final String initialSetting;
  final FieldUndo titleUndo;
  final FieldUndo settingUndo;

  /// The AI's rows of a stored stage set; null for a new one or a copy.
  final StageSetDescribeRows? describe;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final describe = this.describe;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldRow(
          key: titleRowKey,
          id: 'stageSetTitle',
          label: l10n.stageSetTitle,
          onUndo: titleUndo.undo,
          onRedo: titleUndo.redo,
          child: TextField(
            key: const ValueKey('stageSetTitle'),
            controller: title,
            maxLength: typedStageTextLimit(
                StageSetLimits.maxTypedNameLength, initialTitle),
            decoration: InputDecoration(hintText: l10n.aiFieldEmpty),
          ),
        ),
        FieldRow(
          id: 'stageSetSetting',
          label: l10n.stageSetSetting,
          onUndo: settingUndo.undo,
          onRedo: settingUndo.redo,
          child: TextField(
            key: const ValueKey('stageSetSetting'),
            controller: setting,
            maxLength: typedStageTextLimit(
                StageSetLimits.maxTypedSettingLength, initialSetting),
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(hintText: l10n.aiFieldEmpty),
          ),
        ),
        if (describe != null) ...describe.rows(context),
      ],
    );
  }
}

/// The AI's rows of a stored stage set ([StageSetFields.describe]).
final class StageSetDescribeRows {
  const StageSetDescribeRows({
    required this.summary,
    required this.tags,
    required this.summaryUndo,
    required this.tagsUndo,
    required this.onSaveSummary,
    required this.onTags,
    required this.onDescribe,
    required this.saveFirst,
  });

  /// The description's text field.
  final FieldText summary;

  /// The AI's tags as stored.
  final TagSet tags;
  final FieldUndo summaryUndo;
  final FieldUndo tagsUndo;
  final Future<void> Function() onSaveSummary;
  final ValueChanged<TagSet> onTags;

  /// "Let the AI describe this stage set"; null while it can't (unsaved changes, describing,
  /// saving).
  final VoidCallback? onDescribe;

  /// Unsaved changes: a note says to save first.
  final bool saveFirst;

  List<Widget> rows(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return [
      FieldRow(
        id: 'stageSetSummary',
        label: l10n.descriptionLabel,
        onUndo: summaryUndo.undo,
        onRedo: summaryUndo.redo,
        child: FieldTextInput(
          inputKey: const ValueKey('stageSetSummary'),
          text: summary,
          limit: StageSetLimits.maxTypedSettingLength,
          multiline: true,
          onSave: onSaveSummary,
        ),
      ),
      FieldRow(
        id: 'stageSetAiTags',
        label: l10n.aiTagsLabel,
        onUndo: tagsUndo.undo,
        onRedo: tagsUndo.redo,
        child: AiTagChips(tags: tags, onChanged: onTags),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        key: const ValueKey('stageSetDescribeAi'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: onDescribe,
        icon: const Icon(Icons.auto_awesome),
        label: Text(l10n.stageSetDescribe),
      ),
      if (saveFirst)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(l10n.stageSetDescribeSaveFirst,
              key: const ValueKey('stageSetDescribeSaveFirst')),
        ),
    ];
  }
}
