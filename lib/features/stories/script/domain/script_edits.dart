// SPDX-License-Identifier: AGPL-3.0-or-later

import 'backdrop.dart';
import 'script_limits.dart';
import 'script_validation.dart';
import 'story_script.dart';
import 'timeline_step.dart';

/// Where a line ([SayStep]) sits in a script (plan record-in-place, Decision 3): the [scene] by
/// its id, whether it is among the travel's `during` steps ([travel]) or the scene's timeline, and
/// the index path to it: the step's index, then, inside a [TogetherStep], the child's index.
/// Steps have no ids; a path stays valid while only lines are edited (no step is added or
/// removed), which is all the edit operations do.
final class LinePath {
  LinePath(this.scene, List<int> steps, {this.travel = false})
      : steps = List.unmodifiable(steps);

  final String scene;
  final bool travel;
  final List<int> steps;

  @override
  bool operator ==(Object other) =>
      other is LinePath &&
      other.scene == scene &&
      other.travel == travel &&
      other.steps.length == steps.length &&
      Iterable.generate(steps.length).every((i) => other.steps[i] == steps[i]);

  @override
  int get hashCode => Object.hash(scene, travel, Object.hashAll(steps));

  @override
  String toString() =>
      'LinePath($scene${travel ? ', travel' : ''}, ${steps.join('/')})';
}

/// A line of a scene with its [path].
typedef ScriptLine = ({LinePath path, SayStep line});

/// Every line of [scene] in the order it is played (the travel's `during` steps first, then the
/// timeline), with nested steps unpacked.
List<ScriptLine> linesWithPaths(Scene scene) {
  final lines = <ScriptLine>[];
  void walk(List<TimelineStep> steps, bool travel) {
    for (final (i, step) in steps.indexed) {
      switch (step) {
        case SayStep():
          lines
              .add((path: LinePath(scene.id, [i], travel: travel), line: step));
        case TogetherStep(steps: final children):
          for (final (j, child) in children.indexed) {
            if (child is SayStep) {
              lines.add((
                path: LinePath(scene.id, [i, j], travel: travel),
                line: child
              ));
            }
          }
        default:
          break;
      }
    }
  }

  walk(scene.travel?.during ?? const [], true);
  walk(scene.timeline, false);
  return lines;
}

/// The line at [path] in [script]; null when the path names no line.
SayStep? lineAt(StoryScript script, LinePath path) {
  final scene = script.scenes.where((s) => s.id == path.scene).firstOrNull;
  if (scene == null) return null;
  final steps = path.travel ? scene.travel?.during : scene.timeline;
  if (steps == null || path.steps.isEmpty || path.steps.length > 2) return null;
  final first = path.steps[0];
  if (first < 0 || first >= steps.length) return null;
  final step = steps[first];
  if (path.steps.length == 1) return step is SayStep ? step : null;
  if (step is! TogetherStep) return null;
  final second = path.steps[1];
  if (second < 0 || second >= step.steps.length) return null;
  final child = step.steps[second];
  return child is SayStep ? child : null;
}

/// The result of an edit operation: the [Edited] script, or why it was [EditRefused].
sealed class EditResult {
  const EditResult();
}

/// The edit was made: [script] is a new script; the one edited is unchanged.
final class Edited extends EditResult {
  const Edited(this.script);

  final StoryScript script;
}

/// The edit was refused for [reason]; nothing changed. For [EditRefusal.breaksRule], [issues]
/// are the blocking issues the edit would have brought in.
final class EditRefused extends EditResult {
  EditRefused(this.reason, [List<ScriptIssue> issues = const []])
      : issues = List.unmodifiable(issues);

  final EditRefusal reason;
  final List<ScriptIssue> issues;

  @override
  String toString() => 'EditRefused(${reason.name})';
}

/// Why an edit was refused.
enum EditRefusal {
  /// The path names no line of the script (an unknown scene, an index out of range, or a step
  /// that isn't a line).
  noSuchLine,

  /// A line's text would be blank.
  emptyText,

  /// A line's text would be longer than [ScriptLimits.maxLineLength].
  textTooLong,

  /// The line has no recording to remove.
  noRecording,

  /// The edited script would break a blocking rule the script kept before (e.g. a longer line
  /// makes the story too long).
  breaksRule,
}

/// Sets the text of the line at [path] to [text] (trimmed), keeping its speaker and recording
/// (the family re-records a line whose words changed, if it wants).
EditResult setLineText(StoryScript script, LinePath path, String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return EditRefused(EditRefusal.emptyText);
  if (trimmed.runes.length > ScriptLimits.maxLineLength) {
    return EditRefused(EditRefusal.textTooLong);
  }
  return _replaceLine(script, path,
      (line) => SayStep(line.speaker, trimmed, recording: line.recording));
}

/// Lets the line at [path] play the recording [clip] instead of the voice.
EditResult attachRecording(StoryScript script, LinePath path, ClipRef clip) =>
    _replaceLine(script, path,
        (line) => SayStep(line.speaker, line.text, recording: clip));

/// Lets the line at [path] be spoken by the voice again.
EditResult removeRecording(StoryScript script, LinePath path) {
  final line = lineAt(script, path);
  if (line == null) return EditRefused(EditRefusal.noSuchLine);
  if (line.recording == null) return EditRefused(EditRefusal.noRecording);
  return _replaceLine(script, path, (line) => SayStep(line.speaker, line.text));
}

/// [script] from its scene at [index] on, for "Play from this scene": the scenes before are left
/// out, and a first scene entered with a [Pan] (which needs a scene before it) opens with the
/// curtain instead. The script itself is unchanged. Throws a [RangeError] for an index outside
/// the scenes.
StoryScript scriptFromScene(StoryScript script, int index) {
  RangeError.checkValidIndex(index, script.scenes, 'index');
  final scenes = script.scenes.sublist(index);
  final first = scenes.first;
  if (first.transition is Pan) {
    scenes[0] = Scene(
      id: first.id,
      transition: const Curtain(),
      backdrop: first.backdrop,
      onStage: first.onStage,
      travel: first.travel,
      timeline: first.timeline,
      stageWish: first.stageWish,
    );
  }
  return _withScenes(script, scenes);
}

EditResult _replaceLine(
    StoryScript script, LinePath path, SayStep Function(SayStep line) change) {
  final line = lineAt(script, path);
  if (line == null) return EditRefused(EditRefusal.noSuchLine);
  final edited = change(line);

  List<TimelineStep> replaced(List<TimelineStep> steps) {
    final copy = [...steps];
    final first = path.steps[0];
    if (path.steps.length == 1) {
      copy[first] = edited;
    } else {
      final together = copy[first] as TogetherStep;
      copy[first] = TogetherStep([...together.steps]..[path.steps[1]] = edited);
    }
    return copy;
  }

  final scenes = [
    for (final scene in script.scenes)
      if (scene.id != path.scene)
        scene
      else
        Scene(
          id: scene.id,
          transition: scene.transition,
          backdrop: scene.backdrop,
          onStage: scene.onStage,
          travel: switch (scene.travel) {
            final travel? when path.travel => Travel(
                tile: travel.tile,
                screens: travel.screens,
                toward: travel.toward,
                duration: travel.duration,
                during: replaced(travel.during),
                travellers: travel.travellers,
              ),
            final travel => travel,
          },
          timeline: path.travel ? scene.timeline : replaced(scene.timeline),
          stageWish: scene.stageWish,
        ),
  ];
  final result = _withScenes(script, scenes);
  final brought = _newBlockingIssues(script, result);
  if (brought.isNotEmpty) return EditRefused(EditRefusal.breaksRule, brought);
  return Edited(result);
}

StoryScript _withScenes(StoryScript script, List<Scene> scenes) => StoryScript(
    cast: script.cast, scenes: scenes, mood: script.mood, style: script.style);

/// The blocking issues of [after] whose kind [before] didn't have: an edit never makes a story
/// break a rule it kept (a stored story that already breaks a later, tighter limit stays
/// editable, ADR-0006).
List<ScriptIssue> _newBlockingIssues(StoryScript before, StoryScript after) {
  final now = switch (validateScript(after)) {
    ValidScript() => const <ScriptIssue>[],
    InvalidScript(:final issues) => [
        for (final issue in issues)
          if (issue.kind.blocking) issue
      ],
  };
  if (now.isEmpty) return const [];
  final had = switch (validateScript(before)) {
    ValidScript() => const <ScriptIssueKind>{},
    InvalidScript(:final issues) => {
        for (final issue in issues)
          if (issue.kind.blocking) issue.kind
      },
  };
  return [
    for (final issue in now)
      if (!had.contains(issue.kind)) issue
  ];
}
