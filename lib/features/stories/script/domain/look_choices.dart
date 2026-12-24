// SPDX-License-Identifier: AGPL-3.0-or-later

import 'look_id.dart';
import 'look_vocabulary.dart';
import 'story_script.dart';
import 'timeline_step.dart';

/// The looks a writer may choose, by axis (plan writer-looks, Decision 1): what the
/// [LookVocabulary] gave for one request, read once. An axis without entries is unknown here
/// (nothing is checked against it).
final class LookChoices {
  LookChoices(Map<LookAxis, List<LookEntry>> entries)
      : _entries = {
          for (final MapEntry(:key, :value) in entries.entries)
            key: List.unmodifiable(value),
        };

  /// No vocabulary: nothing to offer, nothing checked.
  static final none = LookChoices(const {});

  final Map<LookAxis, List<LookEntry>> _entries;

  /// The entries of [axis], in the definitions' order.
  List<LookEntry> entries(LookAxis axis) => _entries[axis] ?? const [];

  /// Whether any axis has entries.
  bool get isEmpty => _entries.values.every((e) => e.isEmpty);

  /// Whether [axis] has entries (only then are its ids checked).
  bool has(LookAxis axis) => entries(axis).isNotEmpty;

  /// Whether [id] is an entry of [axis].
  bool knows(LookAxis axis, LookId id) => entries(axis).any((e) => e.id == id);

  /// The variants of the stage effect or renderer [kind] (`thunder`, `rain`, `glow`, …).
  List<LookEntry> variantsOf(String kind) => [
        for (final e in entries(LookAxis.variant))
          if (e.effectKind == kind) e
      ];

  /// The glow and light colours (`warm`, `golden`, …): the `glow` variants' names without
  /// their renderer (`glow.warm` → `warm`).
  List<LookId> get colours => [
        for (final e in variantsOf('glow')) LookId(e.id.id.split('.').last),
      ];

  /// Whether [colour] is one of [colours] (true when the vocabulary has none).
  bool knowsColour(LookId colour) =>
      variantsOf('glow').isEmpty || colours.contains(colour);
}

/// A look id of a script that its axis doesn't hold ([unknownLookIds]): where it stands
/// ([scene], 0 first, null for the story's own look; [where], e.g. `look.weather` or
/// `step 3 variant`), its [axis] (a colour is checked against the `glow` variants: [colour])
/// and the [id] as written.
final class UnknownLookId {
  const UnknownLookId(this.axis, this.id,
      {this.scene, required this.where, this.colour = false});

  final LookAxis axis;
  final LookId id;
  final int? scene;
  final String where;
  final bool colour;

  /// What it should have been, in a word (`weather`, `variant of thunder`, `colour`, …).
  String get what => colour ? 'colour' : axis.name;

  @override
  bool operator ==(Object other) =>
      other is UnknownLookId &&
      other.axis == axis &&
      other.id == id &&
      other.scene == scene &&
      other.where == where &&
      other.colour == colour;

  @override
  int get hashCode => Object.hash(axis, id, scene, where, colour);

  @override
  String toString() =>
      'UnknownLookId(${scene == null ? '' : 'scene ${scene! + 1} '}$where: $what "${id.id}")';
}

/// Every look id of [script] that [choices] doesn't hold on its axis (plan writer-looks,
/// Decision 4): the story's mood look and season; each scene's weather, time, mood look,
/// season and variants (a variant also of its renderer); the look steps' ids; a stage effect's
/// variant (one of its effect kind); a glow's and a light's colour; a wash's and particles'
/// preset. An axis [choices] has no entries for isn't checked. The pure gate (`validateScript`)
/// checks only the ids' form; this rule needs the definitions, which the writer reads through
/// the [LookVocabulary] port. In the script's order.
List<UnknownLookId> unknownLookIds(StoryScript script, LookChoices choices) {
  final out = <UnknownLookId>[];
  void check(LookAxis axis, LookId? id, String where, {int? scene}) {
    if (id == null || !choices.has(axis) || choices.knows(axis, id)) return;
    out.add(UnknownLookId(axis, id, scene: scene, where: where));
  }

  void checkColour(LookId? colour, String where, int scene) {
    if (colour == null || choices.knowsColour(colour)) return;
    out.add(UnknownLookId(LookAxis.variant, colour,
        scene: scene, where: where, colour: true));
  }

  check(LookAxis.mood, script.look.mood, 'story mood look');
  check(LookAxis.season, script.look.season, 'story season');
  for (final (s, scene) in script.scenes.indexed) {
    final look = scene.look;
    check(LookAxis.weather, look.weather, 'look weather', scene: s);
    check(LookAxis.time, look.time, 'look time', scene: s);
    check(LookAxis.mood, look.mood, 'look mood', scene: s);
    check(LookAxis.season, look.season, 'look season', scene: s);
    for (final MapEntry(key: renderer, value: id) in look.variants.entries) {
      if (!choices.has(LookAxis.variant)) break;
      final entry = choices
          .entries(LookAxis.variant)
          .where((e) => e.id == id)
          .firstOrNull;
      if (entry == null || id.id.split('.').first != renderer) {
        out.add(UnknownLookId(LookAxis.variant, id,
            scene: s, where: 'look variant of $renderer'));
      }
    }
    void visit(TimelineStep step, String where) {
      switch (step) {
        case TogetherStep(:final steps):
          for (final (i, part) in steps.indexed) {
            visit(part, '$where part ${i + 1}');
          }
        case LookStep(:final weather, :final time, :final season, :final mood):
          check(LookAxis.weather, weather, '$where weather', scene: s);
          check(LookAxis.time, time, '$where time', scene: s);
          check(LookAxis.season, season, '$where season', scene: s);
          check(LookAxis.mood, mood, '$where mood', scene: s);
        case StageEffectStep(:final effect, :final variant?)
            when choices.has(LookAxis.variant):
          // A variant belongs to a renderer named by one of the id's words (`thunder` of
          // `weather:storm:thunder`); an id whose words name no renderer with variants
          // (`weather:storm`, whose parts the script doesn't know) takes any known one.
          final named = [
            for (final kind in effect.segments.skip(1))
              if (choices.variantsOf(kind).isNotEmpty) kind
          ];
          final fits = named.isEmpty
              ? choices.knows(LookAxis.variant, variant)
              : named.any((kind) =>
                  choices.variantsOf(kind).any((e) => e.id == variant));
          if (!fits) {
            out.add(UnknownLookId(LookAxis.variant, variant,
                scene: s, where: '$where variant of ${effect.id}'));
          }
        case GlowStep(:final colour):
          checkColour(colour, '$where glow colour', s);
        case LightStep(:final colour):
          checkColour(colour, '$where light colour', s);
        case ParticlesStep(:final spec?):
          check(LookAxis.particles, spec.preset, '$where particles preset',
              scene: s);
        case WashStep(:final spec):
          check(LookAxis.wash, spec.preset, '$where wash preset', scene: s);
        default:
          break;
      }
    }

    final during = scene.travel?.during ?? const <TimelineStep>[];
    for (final (i, st) in during.indexed) {
      visit(st, 'journey step ${i + 1}');
    }
    for (final (i, st) in scene.timeline.indexed) {
      visit(st, 'step ${i + 1}');
    }
  }
  return out;
}
