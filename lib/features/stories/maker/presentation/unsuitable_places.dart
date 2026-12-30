// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show FigureId, openFigure;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../../script/script.dart';
import '../../stage_sets/stage_sets.dart';
import '../../writing/writing.dart';
import 'story_maker_controller.dart';

/// What a writing screen can open for the places of its blocked request (plan language-check,
/// "Consumers and their fixes"): each fix reuses the screen that already edits that place. A
/// null callback means the place has no fix on this screen. [afterFix] runs after a fix that
/// left the screen (the request is read again).
final class WritingFixes {
  const WritingFixes({
    this.figureName,
    this.stageSetName,
    this.story,
    this.storyLine,
    this.changeIdea,
    this.changeOwnLine,
    this.removeOwnLine,
    this.changeRequest,
    this.renameStory,
    this.afterFix,
  });

  /// The name to show for a figure (by its id) and a stage set (by its id).
  final String? Function(String id)? figureName;
  final String? Function(String id)? stageSetName;

  /// The stored story a change round or a translation sends (its lines are named by scene and
  /// line, and "Change it in the editor" opens it there).
  final Story? story;

  /// Opens the story at a line; null: the editor through [StoryEditing].
  final Future<void> Function(LinePath? at)? storyLine;
  final Future<void> Function()? changeIdea;
  final Future<void> Function(int line)? changeOwnLine;
  final Future<void> Function(int line)? removeOwnLine;
  final Future<void> Function(String? scene)? changeRequest;
  final Future<void> Function()? renameStory;
  final Future<void> Function()? afterFix;
}

/// The place and fixes of one finding of the writer's or the translator's request
/// ([SentTextKind]); an unknown kind is named "Somewhere in the request".
UnsuitablePlace writingPlaceOf(BuildContext context, WidgetRef ref, String kind,
    String? id, WritingFixes fixes) {
  final l10n = AppLocalizations.of(context);
  InputFix fix(String label, Future<void> Function() open) =>
      InputFix(label, () async {
        await open();
        await fixes.afterFix?.call();
      });
  final story = fixes.story;
  Future<void> edit(LinePath? at) async {
    if (fixes.storyLine case final open?) return open(at);
    if (story == null || !context.mounted) return;
    await ref.read(storyEditingProvider).edit(context, story.id, at: at);
  }

  switch (kind) {
    case SentTextKind.prompt:
      return (
        place: l10n.unsuitablePlacePrompt,
        fixes: [
          if (fixes.changeIdea case final open?)
            fix(l10n.unsuitableFixIdea, open),
        ],
      );
    case SentTextKind.ownLine:
      final line = int.tryParse(id ?? '') ?? 0;
      return (
        place: l10n.unsuitablePlaceOwnLine('${line + 1}'),
        fixes: [
          if (fixes.changeOwnLine case final open?)
            fix(l10n.unsuitableFixLine, () => open(line)),
          if (fixes.removeOwnLine case final open?)
            fix(l10n.unsuitableFixRemoveLine, () => open(line)),
        ],
      );
    case SentTextKind.figureName when id != null:
      return (
        place: l10n.unsuitablePlaceFigure(fixes.figureName?.call(id) ?? '…'),
        fixes: [
          fix(l10n.unsuitableFixFigure,
              () => openFigure(context, FigureId(id))),
        ],
      );
    case SentTextKind.stageSetName || SentTextKind.stageSetDescription
        when id != null:
      return (
        place:
            l10n.unsuitablePlaceStageSet(fixes.stageSetName?.call(id) ?? '…'),
        fixes: [
          fix(l10n.unsuitableFixStageSet,
              () => editStageSetDescription(context, StageSetId(id))),
        ],
      );
    case SentTextKind.storyLine when story != null:
      final script = switch (story.content) {
        ScriptedStory(:final script) => script,
      };
      final at = linePathOfText(script, id);
      final line = at == null ? null : lineNumberOf(script, at);
      return (
        place: line == null
            ? l10n.unsuitablePlaceStoryText
            : l10n.unsuitablePlaceStoryLine('${line.scene}', '${line.line}'),
        fixes: [fix(l10n.unsuitableFixStory, () => edit(at))],
      );
    case SentTextKind.storyTitle:
      return (
        place: l10n.unsuitablePlaceStoryTitle,
        fixes: [
          if (fixes.renameStory case final open?)
            fix(l10n.unsuitableFixTitle, open),
        ],
      );
    case SentTextKind.changeRequest:
      return (
        place: l10n.unsuitablePlaceChange,
        fixes: [
          if (fixes.changeRequest case final open?)
            fix(l10n.unsuitableFixChange, () => open(id)),
        ],
      );
    default:
      return (place: l10n.unsuitablePlaceUnlabelled, fixes: const []);
  }
}

/// The line a story text's id names (`s1.t3`, `s1.t3.0`, `s0.d2`, as `storyTexts` names them);
/// null for a role's name, a stage wish or an id the script doesn't hold.
LinePath? linePathOfText(StoryScript script, String? id) {
  final match =
      RegExp(r'^s(\d+)\.([td])(\d+)(?:\.(\d+))?$').firstMatch(id ?? '');
  if (match == null) return null;
  final scene = int.parse(match.group(1)!);
  if (scene >= script.scenes.length) return null;
  return LinePath(
      script.scenes[scene].id,
      [
        int.parse(match.group(3)!),
        if (match.group(4) case final inner?) int.parse(inner),
      ],
      travel: match.group(2) == 'd');
}

/// The scene's and the line's number (1 first, as the editor lists the scene's lines) of [at].
({int scene, int line})? lineNumberOf(StoryScript script, LinePath at) {
  final scene = script.scenes.indexWhere((s) => s.id == at.scene);
  if (scene < 0) return null;
  final line =
      linesWithPaths(script.scenes[scene]).indexWhere((l) => l.path == at);
  return line < 0 ? null : (scene: scene + 1, line: line + 1);
}

/// The blocked request of [problem] (plan language-check): the dialog with each place and its
/// fixes ([writingPlaceOf]); true when the request may be sent again (every word marked fine).
Future<bool> resolveWritingRequest(BuildContext context, WidgetRef ref,
    MakerUnsuitableRequest problem, WritingFixes fixes) async {
  final choice = await resolveUnsuitableInput(context,
      audience: problem.audience,
      findings: problem.findings,
      placeOf: (kind, id) => writingPlaceOf(context, ref, kind, id, fixes));
  return choice == UnsuitableInputChoice.tryAgain;
}
