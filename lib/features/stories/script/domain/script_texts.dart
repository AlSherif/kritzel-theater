// SPDX-License-Identifier: AGPL-3.0-or-later

import 'backdrop.dart';
import 'script_edits.dart';
import 'script_limits.dart';
import 'story_script.dart';
import 'timeline_step.dart';

/// What a text of a script is (plan versions-and-translation).
enum ScriptTextKind {
  /// A cast member's name, shown in captions.
  name,

  /// A line (a [SayStep]'s text): narration or a role's words.
  line,

  /// A scene's stage wish, shown in the story's review.
  stageWish;

  /// The stored limit of a text of this kind, in Unicode code points.
  int get maxLength => switch (this) {
        name => ScriptLimits.maxNameLength,
        line => ScriptLimits.maxLineLength,
        stageWish => ScriptLimits.maxStageWishLength,
      };
}

/// One text of a script the family hears or reads, with a stable [id] (the same for the same
/// script), its [kind] and its stored [maxLength].
final class ScriptText {
  const ScriptText(this.id, this.kind, this.text);

  /// Stable within a script: built from positions (cast index, scene index, step indexes), so
  /// it says nothing about the story and stays short in a request.
  final String id;

  final ScriptTextKind kind;
  final String text;

  int get maxLength => kind.maxLength;

  @override
  bool operator ==(Object other) =>
      other is ScriptText &&
      other.id == id &&
      other.kind == kind &&
      other.text == text;

  @override
  int get hashCode => Object.hash(id, kind, text);

  @override
  String toString() => 'ScriptText($id, ${kind.name})';
}

/// Every text of [script] the family hears or reads, in play order per scene: the cast's names
/// (`n<cast index>`), then each scene's travel lines (`s<scene>.d<step>[.<child>…]`), timeline
/// lines (`s<scene>.t<step>[.<child>…]`, nested ones included) and stage wish (`s<scene>.w`).
/// Steps this version doesn't know ([OpaqueStep]) and every other field are not listed: a text
/// walk copies them unchanged (ADR-0026).
List<ScriptText> storyTexts(StoryScript script) {
  final texts = <ScriptText>[
    for (final (i, member) in script.cast.indexed)
      ScriptText('n$i', ScriptTextKind.name, member.name),
  ];
  void walk(List<TimelineStep> steps, String prefix) {
    for (final (i, step) in steps.indexed) {
      switch (step) {
        case SayStep(:final text):
          texts.add(ScriptText('$prefix$i', ScriptTextKind.line, text));
        case TogetherStep(steps: final children):
          walk(children, '$prefix$i.');
        default:
          break;
      }
    }
  }

  for (final (i, scene) in script.scenes.indexed) {
    walk(scene.travel?.during ?? const [], 's$i.d');
    walk(scene.timeline, 's$i.t');
    if (scene.stageWish case final wish?) {
      texts.add(ScriptText('s$i.w', ScriptTextKind.stageWish, wish));
    }
  }
  return texts;
}

/// [script] with the texts named by id in [texts] (as [storyTexts] lists them) replaced, each
/// trimmed; the others and every other field as they are (a line keeps its speaker and
/// recording, a name its role, figure and voice). [Unchanged] when every text is the same;
/// refused for an id [storyTexts] doesn't list ([EditRefusal.noSuchText]), an empty text
/// ([EditRefusal.emptyText] for a name or a line; an empty stage wish removes it), a text over
/// its stored limit ([EditRefusal.textTooLong]), or a script that breaks a rule it kept
/// ([EditRefusal.breaksRule]).
EditResult withTexts(StoryScript script, Map<String, String> texts) {
  final known = {for (final t in storyTexts(script)) t.id: t};
  final changed = <String, String>{};
  for (final MapEntry(:key, :value) in texts.entries) {
    final text = known[key];
    if (text == null) return EditRefused(EditRefusal.noSuchText);
    final trimmed = value.trim();
    if (trimmed.isEmpty && text.kind != ScriptTextKind.stageWish) {
      return EditRefused(EditRefusal.emptyText);
    }
    if (trimmed.runes.length > text.maxLength) {
      return EditRefused(EditRefusal.textTooLong);
    }
    if (trimmed != text.text) changed[key] = trimmed;
  }
  if (changed.isEmpty) return Unchanged(script);

  List<TimelineStep> rewritten(List<TimelineStep> steps, String prefix) => [
        for (final (i, step) in steps.indexed)
          switch (step) {
            SayStep() when changed.containsKey('$prefix$i') => SayStep(
                step.speaker, changed['$prefix$i']!,
                recording: step.recording, extras: step.extras),
            TogetherStep() => TogetherStep(rewritten(step.steps, '$prefix$i.'),
                extras: step.extras),
            _ => step,
          },
      ];

  final after = StoryScript(
    cast: [
      for (final (i, member) in script.cast.indexed)
        if (changed['n$i'] case final name?)
          CastMember(
              id: member.id,
              name: name,
              figure: member.figure,
              voice: member.voice,
              extras: member.extras)
        else
          member,
    ],
    scenes: [
      for (final (i, scene) in script.scenes.indexed)
        Scene(
          id: scene.id,
          transition: scene.transition,
          backdrop: scene.backdrop,
          onStage: scene.onStage,
          travel: switch (scene.travel) {
            final travel? => Travel(
                tile: travel.tile,
                screens: travel.screens,
                toward: travel.toward,
                duration: travel.duration,
                during: rewritten(travel.during, 's$i.d'),
                travellers: travel.travellers,
                extras: travel.extras,
              ),
            null => null,
          },
          timeline: rewritten(scene.timeline, 's$i.t'),
          stageWish: switch (changed['s$i.w']) {
            null => scene.stageWish,
            '' => null,
            final wish => wish,
          },
          extras: scene.extras,
        ),
    ],
    mood: script.mood,
    style: script.style,
    extras: script.extras,
  );
  return checkedEdit(script, after);
}
