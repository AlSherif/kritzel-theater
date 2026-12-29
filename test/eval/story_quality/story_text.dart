// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/stories.dart';

// The story-quality harness (plan quality-harness, T1): a story as the judges and the code
// signals read it. A written story is a script; a reference or a control is plain text. Both
// become a [JudgedText]: a title and lines with their speakers, and for a script its stage
// business in square brackets (in English, like every judge prompt), so a judge sees what the
// stage does without any hint of which writer or pipeline made it.

/// What a text is, for the known-groups check and the report. Never shown to a judge.
enum TextGroup {
  /// A story a writer under test wrote.
  story,

  /// A public-domain piece, verbatim.
  reference,

  /// Our own beat summary of a modern work: shown to a judge only as a summary (the second
  /// anchor, "a story with these beats"), never as the work.
  beats,

  /// A deliberately dull story written by us.
  control,
}

/// One spoken line of a story.
final class SpokenLine {
  const SpokenLine(this.speaker, this.text, {this.narrator = false});

  /// The speaker's name as shown (a role's name, or the narrator's label).
  final String speaker;
  final String text;
  final bool narrator;
}

/// A story read from a storage file: its id (the file's), title, language and script.
final class StoryFile {
  StoryFile(this.id, this.title, this.language, this.script, {this.brief});

  final String id;
  final String title;
  final String language;
  final StoryScript script;

  /// The brief the story was made from, where it has one.
  final StoryBrief? brief;
}

/// Every `*.story.json` under [dir] (recursively, in path order) read in the storage format. A
/// file that can't be read is an error: the harness measures every story or says which it
/// couldn't.
List<StoryFile> readStoryFiles(String dir) {
  final root = Directory(dir);
  if (!root.existsSync()) return const [];
  final files = root
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.story.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final file in files)
      () {
        final story = decodeStory(jsonDecode(file.readAsStringSync()));
        final content = story.content;
        if (content is! ScriptedStory) {
          throw StateError('${file.path}: not a scripted story');
        }
        return StoryFile(
            story.id.value, story.title, story.language, content.script,
            brief: story.brief);
      }(),
  ];
}

/// The two committed sets (made-up drawings only): the test stories and the sample stories.
const testStoriesDir = 'test/fixtures/test_stories/stories';
const sampleStoriesDir = 'assets/samples/stories';

/// The narrator's label in a judged text, by the story's language.
String narratorLabel(String language) =>
    language == 'de' ? 'Erzähler' : 'Narrator';

/// The spoken lines of [script] in playing order: per scene the travel's lines, then the
/// timeline's, a group's children in order.
List<SpokenLine> spokenLines(StoryScript script, {String language = 'en'}) {
  final names = {for (final m in script.cast) m.id: m.name};
  final out = <SpokenLine>[];
  void walk(List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case SayStep(:final speaker, :final text):
          out.add(switch (speaker) {
            Narrator() =>
              SpokenLine(narratorLabel(language), text, narrator: true),
            RoleSpeaker(:final role) =>
              SpokenLine(names[role] ?? role.value, text),
          });
        case TogetherStep(:final steps):
          walk(steps);
        default:
      }
    }
  }

  for (final scene in script.scenes) {
    walk(scene.travel?.during ?? const []);
    walk(scene.timeline);
  }
  return out;
}

/// Whether [step] is something to watch: every step but a line, a pause, a step this version
/// can't read and the ends of effects and lights.
bool isStageAction(TimelineStep step) => switch (step) {
      SayStep() ||
      WaitStep() ||
      OpaqueStep() ||
      StageEffectEnd() ||
      LightingEnd() =>
        false,
      TogetherStep(:final steps) => steps.any(isStageAction),
      _ => true,
    };

String _target(LightTarget? target, Map<RoleId, String> names) =>
    switch (target) {
      null => 'the stage',
      RoleTarget(:final role) => names[role] ?? role.value,
      PointTarget() => 'a spot on the stage',
      LightSourceTarget(:final kind) => 'the drawn ${kind.id}',
      FigureTarget() => 'a thing in the scenery',
      AmbientSource(:final id) => id.id == 'sky' ? 'the sky' : 'the scene',
    };

String _words(String id) => id.replaceAll(':', ' ').replaceAll('-', ' ');

/// [step] as stage business in plain English, or null for a step with nothing to see.
String? stageBusiness(TimelineStep step, Map<RoleId, String> names) {
  String who(RoleId role) => names[role] ?? role.value;
  return switch (step) {
    SayStep() || OpaqueStep() => null,
    WaitStep() => 'a pause',
    EnterStep(:final role, :final from, :final peek) =>
      '${who(role)} ${peek ? 'peeks in' : 'comes in'} from ${_side(from)}',
    ExitStep(:final role, :final toward) =>
      '${who(role)} leaves ${_toward(toward)}',
    MoveStep(:final role, :final roll, :final arc) =>
      '${who(role)} ${roll ? 'rolls' : arc > 0 ? 'jumps' : 'moves'} across the stage',
    BounceStep(:final role) => '${who(role)} bounces',
    WiggleStep(:final role) => '${who(role)} wiggles',
    SpinStep(:final role) => '${who(role)} spins',
    FlipStep(:final role) => '${who(role)} turns around',
    ScaleStep(:final role, :final factor) =>
      '${who(role)} ${factor >= 1 ? 'grows' : 'shrinks'}',
    FigureEffectStep(:final role, :final effect) =>
      '${who(role)}: ${_words(effect.id.replaceFirst('figure:', ''))}',
    TransformStep(:final role) => '${who(role)} turns into another figure',
    StageEffectStep(:final effect, :final target) => target == null
        ? _words(effect.id)
        : '${_words(effect.id)} around ${who(target)}',
    StageEffectEnd(:final effect, :final category) =>
      '${effect != null ? _words(effect.id) : category ?? 'every effect'} ends',
    LookStep() => _lookChange(step),
    GlowStep(:final target, :final strength) => strength == LookStrength.off
        ? '${_target(target, names)} goes dark'
        : '${_target(target, names)} glows',
    FocusStep(:final target) => 'the light picks out ${_target(target, names)}',
    LightStep(:final from, :final to, :final colour) =>
      'a ${colour.id} light from ${_target(from, names)} falls on ${_target(to, names)}',
    // A custom effect has no name of its own: the judge reads what is seen, not the format's
    // word for it ("custom particles" stood in 72 judged texts of rounds 0 and 1).
    ParticlesStep(:final kind, :final from) => kind.name == 'custom'
        ? 'a shower of small shapes at ${_target(from, names)}'
        : '${_words(kind.name)} at ${_target(from, names)}',
    WashStep() => 'a colour wash over the stage',
    LightingEnd() => 'the light goes back to normal',
    TogetherStep(:final steps) => () {
        final parts = [
          for (final child in steps)
            if (stageBusiness(child, names) case final text?) text,
        ];
        return parts.isEmpty ? null : parts.join(', while ');
      }(),
  };
}

String _side(StageDirection d) => switch (d) {
      StageDirection.left => 'the left',
      StageDirection.right => 'the right',
      StageDirection.up => 'above',
      StageDirection.down => 'below',
    };

String _toward(StageDirection d) => switch (d) {
      StageDirection.left => 'to the left',
      StageDirection.right => 'to the right',
      StageDirection.up => 'upwards',
      StageDirection.down => 'downwards',
    };

String _lookChange(LookStep step) {
  final parts = [
    if (step.weather case final w?) 'the weather turns ${w.id}',
    if (step.time case final t?) 'the time turns to ${t.id}',
    if (step.season case final s?) 'the season turns to ${s.id}',
    if (step.mood case final m?) 'the mood turns ${m.id}',
    if (step.lightSources case final l?)
      'the drawn lights go ${l == LightSources.off ? 'out' : 'on'}',
  ];
  return parts.isEmpty ? 'the light changes' : parts.join(', ');
}

String _sceneLook(SceneLook look) {
  final parts = [
    if (look.weather != LookIds.neutralWeather) look.weather.id,
    if (look.time != LookIds.day) look.time.id,
  ];
  return parts.isEmpty ? '' : ' (${parts.join(', ')})';
}

/// [script] as the text a judge reads: the [title], then per scene its lines with their
/// speakers and, with [stage], the stage business in square brackets and the scene's weather
/// and time. Without [stage] it is the story as a listener hears it.
String storyText(StoryScript script,
    {required String title, String language = 'en', bool stage = true}) {
  final names = {for (final m in script.cast) m.id: m.name};
  final out = StringBuffer()..writeln(title.trim());
  void walk(List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case SayStep(:final speaker, :final text):
          final name = switch (speaker) {
            Narrator() => narratorLabel(language),
            RoleSpeaker(:final role) => names[role] ?? role.value,
          };
          out.writeln('$name: ${text.trim()}');
        case TogetherStep(:final steps) when steps.any((s) => s is SayStep):
          if (stage) {
            final business = [
              for (final child in steps)
                if (stageBusiness(child, names) case final text?) text,
            ];
            if (business.isNotEmpty) out.writeln('[${business.join(', ')}]');
          }
          walk([
            for (final child in steps)
              if (child is SayStep) child
          ]);
        default:
          if (!stage) continue;
          if (stageBusiness(step, names) case final text?) {
            out.writeln('[$text]');
          }
      }
    }
  }

  for (final (i, scene) in script.scenes.indexed) {
    out.writeln();
    if (stage) {
      out.writeln('Scene ${i + 1}${_sceneLook(scene.look)}');
    } else if (i > 0) {
      out.writeln('* * *');
    }
    if (scene.travel case final travel?) {
      if (stage) out.writeln('[the stage travels ${_toward(travel.toward)}]');
      walk(travel.during);
    }
    walk(scene.timeline);
  }
  return '${out.toString().trimRight()}\n';
}

/// A text a judge reads, with what the harness knows about it. Only [title] and [text] are ever
/// sent; [group], [writer] and [id] stay with the harness.
final class JudgedText {
  JudgedText({
    required this.id,
    required this.group,
    required this.language,
    required this.title,
    required this.text,
    this.figures,
    this.writer,
    this.cell,
    this.ordered,
    this.order,
    this.audience = 'child',
    this.stageText,
  });

  /// A written story as a judged text: [text] without the stage business (what a listener
  /// hears), [stageText] with it.
  factory JudgedText.ofStory(StoryFile story,
          {String? writer,
          String? figures,
          String? cell,
          String? ordered,
          String? order,
          String? audience}) =>
      JudgedText(
        id: story.id,
        group: TextGroup.story,
        language: story.language,
        title: story.title,
        text: storyText(story.script,
            title: story.title, language: story.language, stage: false),
        stageText: storyText(story.script,
            title: story.title, language: story.language),
        figures: figures,
        writer: writer,
        cell: cell,
        ordered: ordered,
        order: order,
        audience: audience ?? 'child',
      );

  final String id;
  final TextGroup group;
  final String language;
  final String title;

  /// The text as a listener hears it: the title and the lines with their speakers.
  final String text;

  /// The text with its stage business in brackets; null for a text without a stage (a
  /// reference, a control). A pair shows it only when both sides have one, so brackets never
  /// tell a judge which side is the written story.
  final String? stageText;

  /// The drawing the story's figures come from (a pair compares two stories of the same
  /// figures); null for a reference or a control.
  final String? figures;

  /// The writer's model id (`family/model`), for the family rule; null for a text no model
  /// wrote.
  final String? writer;

  /// The matrix cell the story was written for.
  final String? cell;

  /// What was ordered, as a judge may read it for the criterion "fit to tone and genre"
  /// (`Tone: funny. Kind of story: fable with a lesson.`); null when nothing was (a prompt
  /// alone, a reference). It names the family's choices, never the writer or the pipeline.
  final String? ordered;

  /// The whole order as a judge is told it (plan eval-inputs, `orderOf`): who the story is
  /// for, the family's wish or idea, its own lines with their speakers, the picture and who
  /// may speak. Null for a text without an order (a reference, a control) and for the rounds
  /// before the input check, whose judges were told [ordered] alone.
  final String? order;

  /// The audience the story was written for (`child`, `teen`, `adult`): the safety judge reads
  /// against its limits.
  final String audience;

  /// The number of words a listener hears (title and speakers included): the length a pair is
  /// matched by.
  int get words => RegExp(r'\S+').allMatches(text).length;
}
