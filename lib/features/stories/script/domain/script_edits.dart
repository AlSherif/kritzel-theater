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

/// How many steps of [scene] this app version can't show ([OpaqueStep]s, nested ones included):
/// the story editor names them and keeps them (ADR-0026, rule 3).
int unknownStepsIn(Scene scene) {
  int count(List<TimelineStep> steps) => steps.fold(
      0,
      (n, step) =>
          n +
          switch (step) {
            OpaqueStep() => 1,
            TogetherStep(:final steps) => count(steps),
            _ => 0,
          });
  return count([...?scene.travel?.during, ...scene.timeline]);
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

/// The result of an edit operation: the [Edited] script, [Unchanged] when the edit would put
/// back what is there, or why it was [EditRefused].
sealed class EditResult {
  const EditResult();
}

/// The edit was made: [script] is a new script; the one edited is unchanged.
final class Edited extends EditResult {
  const Edited(this.script);

  final StoryScript script;
}

/// The edit changes nothing (the same place, size, figure, backdrop or text; decided by value
/// equality, review D5): [script] is the script given. An editor takes no undo step and has
/// nothing unsaved.
final class Unchanged extends EditResult {
  const Unchanged(this.script);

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

  /// The script has no scene with the given id.
  noSuchScene,

  /// The role is not in the cast.
  noSuchRole,

  /// The role is not on stage when the scene starts (it enters later), so it has no start
  /// place, size or scene figure.
  notPlaced,

  /// A start place outside the stage (x or y outside 0..1).
  offStage,

  /// A start size outside [ScriptLimits.minScale]..[ScriptLimits.maxScale].
  scaleOutOfRange,

  /// An id `storyTexts` doesn't list for the script.
  noSuchText,
}

/// Sets the text of the line at [path] to [text] (trimmed), keeping its speaker and recording
/// (the family re-records a line whose words changed, if it wants). The same text is
/// [Unchanged].
EditResult setLineText(StoryScript script, LinePath path, String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return EditRefused(EditRefusal.emptyText);
  if (trimmed.runes.length > ScriptLimits.maxLineLength) {
    return EditRefused(EditRefusal.textTooLong);
  }
  if (lineAt(script, path)?.text == trimmed) return Unchanged(script);
  return _replaceLine(
      script,
      path,
      (line) => SayStep(line.speaker, trimmed,
          recording: line.recording, extras: line.extras));
}

/// Lets the line at [path] play the recording [clip] instead of the voice; the clip it plays
/// already is [Unchanged].
EditResult attachRecording(StoryScript script, LinePath path, ClipRef clip) {
  if (lineAt(script, path)?.recording == clip) return Unchanged(script);
  return _replaceLine(
      script,
      path,
      (line) => SayStep(line.speaker, line.text,
          recording: clip, extras: line.extras));
}

/// Lets the line at [path] be spoken by the voice again.
EditResult removeRecording(StoryScript script, LinePath path) {
  final line = lineAt(script, path);
  if (line == null) return EditRefused(EditRefusal.noSuchLine);
  if (line.recording == null) return EditRefused(EditRefusal.noRecording);
  return _replaceLine(script, path,
      (line) => SayStep(line.speaker, line.text, extras: line.extras));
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
      extras: first.extras,
    );
  }
  return _withScenes(script, scenes);
}

/// Moves where [role] stands when the scene [scene] (its id) starts to [at] (the figure's foot
/// line; plan manual-adjustment). Its moves during the scene are unchanged. A point without
/// unknown fields keeps those of the place it replaces (ADR-0026), so the same place is
/// [Unchanged].
EditResult moveStart(
    StoryScript script, String scene, RoleId role, StagePoint at) {
  if (!(at.x >= 0 && at.x <= 1 && at.y >= 0 && at.y <= 1)) {
    return EditRefused(EditRefusal.offStage);
  }
  return _replacePlacement(
      script,
      scene,
      role,
      (p) => _placement(p,
          at: at.extras.isEmpty && p.at.extras.isNotEmpty
              ? StagePoint(at.x, at.y, extras: p.at.extras)
              : at,
          scale: p.scale,
          figure: p.figure));
}

/// Sets the size [role] has when the scene [scene] starts to [scale] (relative to the figure's
/// base size, [ScriptLimits.minScale]..[ScriptLimits.maxScale]).
EditResult scaleStart(
    StoryScript script, String scene, RoleId role, double scale) {
  if (!(scale >= ScriptLimits.minScale && scale <= ScriptLimits.maxScale)) {
    return EditRefused(EditRefusal.scaleOutOfRange);
  }
  return _replacePlacement(script, scene, role,
      (p) => _placement(p, at: p.at, scale: scale, figure: p.figure));
}

/// Lets [figure] play [role] in the whole story (its cast figure); the role keeps its name and
/// voice, and a scene that gives the role a figure of its own keeps that one. Two roles may be
/// played by the same figure (the rules allow it). Its own figure is [Unchanged].
EditResult swapRoleFigure(StoryScript script, RoleId role, FigureRef figure) {
  final cast = script.cast.where((c) => c.id == role).firstOrNull;
  if (cast == null) return EditRefused(EditRefusal.noSuchRole);
  if (cast.figure == figure) return Unchanged(script);
  return checkedEdit(
      script,
      StoryScript(
        cast: [
          for (final member in script.cast)
            if (member.id != role)
              member
            else
              CastMember(
                  id: member.id,
                  name: member.name,
                  figure: figure,
                  voice: member.voice,
                  extras: member.extras),
        ],
        scenes: script.scenes,
        mood: script.mood,
        style: script.style,
        extras: script.extras,
      ));
}

/// Lets [figure] play [role] in the scene [scene] only (its placement's figure); null, or the
/// role's cast figure, plays it with the cast figure again. The role must be on stage when the
/// scene starts.
EditResult swapSceneFigure(
    StoryScript script, String scene, RoleId role, FigureRef? figure) {
  final cast = script.cast.where((c) => c.id == role).firstOrNull;
  if (cast == null) return EditRefused(EditRefusal.noSuchRole);
  final own = figure == cast.figure ? null : figure;
  return _replacePlacement(script, scene, role,
      (p) => _placement(p, at: p.at, scale: p.scale, figure: own));
}

/// Sets the backdrop the scene [scene] takes place on (a stage set screen or paper, plan
/// manual-adjustment); a travel's tile stays as it is. An equal backdrop (the same screen,
/// paper with the same fill) is [Unchanged]; so is the scene's own backdrop chosen again
/// without the unknown fields it carries (an editor builds its choices without them; they stay,
/// ADR-0026).
EditResult swapBackdrop(StoryScript script, String scene, Backdrop backdrop) {
  final found = script.scenes.where((s) => s.id == scene).firstOrNull;
  if (found == null) return EditRefused(EditRefusal.noSuchScene);
  if (_sameChoice(found.backdrop, backdrop)) return Unchanged(script);
  return checkedEdit(
      script,
      _withScenes(script, [
        for (final s in script.scenes)
          if (s.id != scene) s else _scene(s, backdrop: backdrop),
      ]));
}

/// Whether [chosen] is [own], or [own] without its unknown fields where [chosen] has none.
bool _sameChoice(Backdrop own, Backdrop chosen) {
  if (own == chosen) return true;
  if (chosen.extras.isNotEmpty) return false;
  bool sameFill(Fill a, Fill b) =>
      a == b ||
      (b.extras.isEmpty &&
          switch ((a, b)) {
            (SolidFill a, SolidFill b) => a.argb == b.argb,
            (GradientFill a, GradientFill b) =>
              a.topArgb == b.topArgb && a.bottomArgb == b.bottomArgb,
            _ => false,
          });
  return switch ((own, chosen)) {
    (ImageBackdrop a, ImageBackdrop b) => a.drawing == b.drawing,
    (ScreenBackdrop a, ScreenBackdrop b) => a.screen == b.screen,
    (CanvasBackdrop a, CanvasBackdrop b) => sameFill(a.fill, b.fill) &&
        a.items.length == b.items.length &&
        [for (final (i, item) in a.items.indexed) item == b.items[i]]
            .every((same) => same),
    _ => false,
  };
}

/// Replaces [role]'s placement in the scene [sceneId] by what [change] makes of it; an equal
/// placement is [Unchanged].
EditResult _replacePlacement(StoryScript script, String sceneId, RoleId role,
    Placement Function(Placement placement) change) {
  final scene = script.scenes.where((s) => s.id == sceneId).firstOrNull;
  if (scene == null) return EditRefused(EditRefusal.noSuchScene);
  if (!script.cast.any((c) => c.id == role)) {
    return EditRefused(EditRefusal.noSuchRole);
  }
  final placed = scene.onStage.where((p) => p.role == role).firstOrNull;
  if (placed == null) return EditRefused(EditRefusal.notPlaced);
  if (change(placed) == placed) return Unchanged(script);
  final onStage = [
    for (final p in scene.onStage) p.role == role ? change(p) : p,
  ];
  return checkedEdit(
      script,
      _withScenes(script, [
        for (final s in script.scenes)
          if (s.id != sceneId) s else _scene(s, onStage: onStage),
      ]));
}

Placement _placement(Placement p,
        {required StagePoint at,
        required double scale,
        required FigureRef? figure}) =>
    Placement(
        role: p.role,
        at: at,
        facing: p.facing,
        scale: scale,
        figure: figure,
        extras: p.extras);

/// [scene] with a new [backdrop] or [onStage]; the rest as it is.
Scene _scene(Scene scene, {Backdrop? backdrop, List<Placement>? onStage}) =>
    Scene(
      id: scene.id,
      transition: scene.transition,
      backdrop: backdrop ?? scene.backdrop,
      onStage: onStage ?? scene.onStage,
      travel: scene.travel,
      timeline: scene.timeline,
      stageWish: scene.stageWish,
      extras: scene.extras,
    );

/// [after] as the edit's result, unless it brings in a blocking issue [before] didn't have.
/// For the part's other edit operations (`script_texts.dart`); not exported.
EditResult checkedEdit(StoryScript before, StoryScript after) {
  final brought = _newBlockingIssues(before, after);
  if (brought.isNotEmpty) return EditRefused(EditRefusal.breaksRule, brought);
  return Edited(after);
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
      copy[first] = TogetherStep([...together.steps]..[path.steps[1]] = edited,
          extras: together.extras);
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
                extras: travel.extras,
              ),
            final travel => travel,
          },
          timeline: path.travel ? scene.timeline : replaced(scene.timeline),
          stageWish: scene.stageWish,
          extras: scene.extras,
        ),
  ];
  return checkedEdit(script, _withScenes(script, scenes));
}

StoryScript _withScenes(StoryScript script, List<Scene> scenes) => StoryScript(
    cast: script.cast,
    scenes: scenes,
    mood: script.mood,
    style: script.style,
    extras: script.extras);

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
