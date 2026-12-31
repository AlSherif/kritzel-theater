// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show AiAudience, AudienceRules, FixedAudience;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show DefaultRole;
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags, TagCategory;
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show placedStartScale, screenRefOf;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart'
    as llm show readStory;
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_format.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart'
    show mapWrittenStory;
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_instructions.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../features/stories/writing/look_vocabulary_fixture.dart'
    show shippedLookCatalog, shippedLookChoices;
import 'ai_scan_eval.dart'
    show CallRecord, RecordingClient, effortOf, modelIdOf, modelSlug;
import 'ai_wishes_report.dart' show askedJson, askedOf, wishesTable;
import '../support/test_photos.dart' show photosDir;
import 'send_hooks.dart';
import 'story_inputs.dart';
import '../features/stories/playwright/craft_deck_fixture.dart';

// The writer's evaluation runner (plan script-author, review B8; grown from the story spike's
// runner): the app's own request builder (`buildStoryRequest`) over the spike's inputs turned
// into stage sets and figure facts, and the app's own writer (`OpenRouterScriptAuthor`: one
// retry, one repair round, the change round) on the app's gateway (`PolicyGateway`: kid-safe
// preamble, limits, output check) and client (`OpenAiCompatibleProvider`: `data_collection: deny`),
// text only. The key comes from the environment only and is never written anywhere. Each job's
// sends and answers, its playable script (storage format) and its measures are written to
// `build/eval/script-author/` (not committed); results of earlier rounds are kept (merged by
// job). Each job records what its AI asked for (`asked`, the writer's filtered wishes; plan
// ai-wishes-and-test-stories) and `wishes.md` sums them up: every live check's evaluation
// section has that "What the AI asked for" table (docs/evaluations/looks.md, "How to watch the
// looks"). Stories written for the test pack are kept in test/fixtures/test_stories/ (see
// tool/test_pack/test_pack_test.dart), never only in `build/`.

/// Where the results go (git-ignored `build/`).
const writerOut = 'build/eval/script-author';

/// The flows: write a story; change it as the prompt's change requests ask.
enum Flow { write, change }

/// What a job writes: the spike's prompt with the family's own lines and the modifier ids of
/// the app's list (Decision 16).
final class WriterPrompt {
  const WriterPrompt(this.id, this.input, this.language, this.text,
      {this.ownLines = const [],
      this.tone,
      this.genre,
      this.seed,
      this.changes = const [],
      this.rewrites = const [],
      this.instructionRewrites = const [],
      this.variant});

  /// The spike's [prompt] as the writer gets it (modifiers by id).
  factory WriterPrompt.of(StoryPrompt prompt) =>
      WriterPrompt(prompt.id, prompt.input, prompt.language, prompt.text,
          tone: prompt.tone?.id,
          genre: prompt.genre?.id,
          seed: prompt.seed?.id,
          changes: prompt.changes);

  final String id;
  final String input;
  final String language;
  final String text;
  final List<String> ownLines;
  final String? tone, genre, seed;

  /// `first` or `last` scene → the request.
  final List<({String at, String request})> changes;

  /// Lines of the request text swapped before each send (plan modifiers-round-2): a modifier's
  /// line of the app's list (`from`) for a candidate text (`to`). The first send must hold every
  /// `from`, or the job stops before it is sent.
  final List<({String from, String to})> rewrites;

  /// Parts of the instructions swapped before each send (plan effects-round-2, T3: an arm's
  /// effect menu); the first send must hold every `from`, or the job stops before it is sent.
  final List<({String from, String to})> instructionRewrites;

  /// Which candidate text the job sends (`tone:funny@r2`, `seed:mixUp@new`), for the results;
  /// null for the app's own texts.
  final String? variant;

  WriterPrompt copyWith(
          {String? id,
          String? language,
          String? text,
          List<String>? ownLines}) =>
      WriterPrompt(
          id ?? this.id, input, language ?? this.language, text ?? this.text,
          ownLines: ownLines ?? this.ownLines,
          tone: tone,
          genre: genre,
          seed: seed,
          changes: changes,
          rewrites: rewrites,
          instructionRewrites: instructionRewrites,
          variant: variant);
}

/// [request] with each of [rewrites] applied to its text parts and each of [instructions] to its
/// instructions; with [strict], a `from` that no part (or the instructions) holds throws a
/// [StateError] (the candidate would not be sent).
AiRequest rewriteRequest(
    AiRequest request, List<({String from, String to})> rewrites,
    {bool strict = false,
    List<({String from, String to})> instructions = const []}) {
  if (strict) {
    for (final r in instructions) {
      if (!request.instructions.contains(r.from)) {
        throw StateError('rewrite not found in the instructions: ${r.from}');
      }
    }
  }
  if (instructions.isNotEmpty) {
    // copyWith keeps the request's check and repair (the gateway's loop, plan provider-port).
    request = request.copyWith(
        instructions: instructions.fold<String>(
            request.instructions, (t, r) => t.replaceAll(r.from, r.to)));
  }
  if (rewrites.isEmpty) return request;
  final texts = [
    for (final p in request.parts)
      if (p is AiText) p.text
  ];
  if (strict) {
    for (final r in rewrites) {
      if (!texts.any((t) => t.contains(r.from))) {
        throw StateError('rewrite not found in the request: ${r.from}');
      }
    }
  }
  String apply(String text) =>
      rewrites.fold(text, (t, r) => t.replaceAll(r.from, r.to));
  return request.copyWith(parts: [
    for (final p in request.parts)
      if (p is AiText) AiText(apply(p.text)) else p
  ]);
}

/// One prompt per modifier of [ids] (`tone:dreamy`, `genre:ballad`, `seed:rescue` …) on the
/// prompt [base] (its text and changes; none of its own modifiers).
List<WriterPrompt> modifierCheckPrompts(
        WriterPrompt base, Iterable<String> ids) =>
    [
      for (final id in ids)
        () {
          final [kind, value] = id.split(':');
          return WriterPrompt(
              '${base.id}__$kind-$value', base.input, base.language, base.text,
              tone: kind == 'tone' ? value : null,
              genre: kind == 'genre' ? value : null,
              seed: kind == 'seed' ? value : null,
              changes: base.changes);
        }(),
    ];

// ---------------------------------------------------------------------------------------------
// The spike's inputs as the app's material.

StageRole _roleOf(DefaultRole role) => switch (role) {
      DefaultRole.fixed => StageRole.fixed,
      DefaultRole.movable => StageRole.movable,
      DefaultRole.actor => StageRole.actor,
    };

/// The plate of [photo] (the photo with its taken-out figures painted out).
FigureRef plateOf(InputPhoto photo) => FigureRef('plate:${photo.name}');

PlacedFigure _placed(String place, InputFigure f) => PlacedFigure.placed(
      id: PlacedFigureId('$place-${f.finding}'),
      figure: FigureRef(f.id),
      x: f.x,
      y: f.y,
      scale: f.scale,
      facing: f.looks == 'left' ? Facing.left : Facing.right,
      role: _roleOf(f.role),
      makesSounds: f.makesSounds,
      name: f.name.isEmpty ? null : f.name,
    );

StageScreen _screen(InputPlace place, {required bool withWay}) => StageScreen(
      id: ScreenId(place.id),
      base: PlateScreenBase(plateOf(place.photo)),
      figures: [
        for (final f in place.placed) _placed(place.id, f),
        // What is painted into the plate stands where it was drawn, fixed.
        for (final f in place.painted) _placed(place.id, f),
      ],
      way: withWay && place.way != null
          ? ScreenWay(toward: ScreenDirection.values.byName(place.way!))
          : null,
    );

typedef _DrawingText = ({
  String? title,
  List<String> style,
  List<String> technique
});

_DrawingText _drawingOf(InputPhoto? photo) {
  if (photo == null) return (title: null, style: const [], technique: const []);
  final d = photo.analysis.drawing;
  return (
    title: d.title,
    style: d.tags.words[TagCategory.style] ?? const [],
    technique: d.tags.words[TagCategory.technique] ?? const [],
  );
}

/// [input] as the app's material: a stage set (one per input, its places as screens along
/// their ways) or, for the library and the photos, one stage set of one screen per background;
/// the figures it offers besides the placed ones; the facts of every figure and plate.
({
  List<StageSet> stageSets,
  List<FigureRef> chosen,
  Map<FigureRef, FigureFacts> facts
}) inputMaterial(StoryInput input,
    {Map<String, InputPhoto> photos = const {}}) {
  final now = DateTime.utc(2026, 12, 19);
  final List<StageSet> sets;
  if (input.kind == InputKind.stageSet || input.kind == InputKind.path) {
    sets = [
      StageSet(
        id: StageSetId(input.id),
        title: input.title,
        setting: input.setting,
        screens: [for (final p in input.places) _screen(p, withWay: true)],
        createdAt: now,
        updatedAt: now,
      ),
    ];
  } else {
    sets = [
      for (final p in input.places)
        StageSet(
          id: StageSetId('${input.id}-${p.id}'),
          title: p.label ?? p.photo.analysis.drawing.stageSetTitle,
          setting: p.photo.analysis.drawing.setting,
          screens: [_screen(p, withWay: false)],
          createdAt: now,
          updatedAt: now,
        ),
    ];
  }
  final placed = {
    for (final set in sets)
      for (final screen in set.screens)
        for (final f in screen.figures) f.figure,
  };
  final byName = {
    ...photos,
    for (final p in input.places) p.photo.name: p.photo,
  };
  final figures = <InputFigure>{
    ...input.figures,
    for (final p in input.places) ...[...p.placed, ...p.photo.figures],
  };
  final facts = <FigureRef, FigureFacts>{
    for (final p in input.places)
      plateOf(p.photo): () {
        final d = _drawingOf(p.photo);
        return FigureFacts(
            drawingTitle: d.title,
            drawingStyle: d.style,
            drawingTechnique: d.technique,
            plate: true);
      }(),
    for (final f in figures)
      FigureRef(f.id): () {
        final d = _drawingOf(byName[f.photo]);
        return FigureFacts(
          name: f.name.isEmpty ? null : f.name,
          role: _roleOf(f.role),
          makesSounds: f.makesSounds,
          what: f.data.what,
          summary: f.data.summary,
          sizeClass: f.data.sizeClass?.name,
          tags: f.data.tags.prefixed,
          looks: switch (f.looks) {
            'unknown' || 'none' => null,
            final l => l,
          },
          startScale: placedStartScale(
              plate: false,
              sizeClass: f.data.sizeClass?.name,
              baseHeightShare: 0.35,
              live: true),
          drawingTitle: d.title,
          drawingStyle: d.style,
          drawingTechnique: d.technique,
        );
      }(),
  };
  return (
    stageSets: sets,
    chosen: [
      for (final f in input.figures)
        if (!placed.contains(FigureRef(f.id))) FigureRef(f.id),
    ],
    facts: facts,
  );
}

/// The light words of the test photos (plan writer-looks): the light sources of
/// `lights.json` of the photo set (the lighting truth) as the scan's `light`
/// words, its windows and screens among the optional finds as `optional` lights (they glow only
/// with a glow step). The eval's inputs carry no light tags of their own.
final Map<String, List<LightTags>> photoLights = () {
  final file = File('$photosDir/lights.json');
  final photos = (jsonDecode(file.readAsStringSync())
      as Map<String, Object?>)['photos']! as Map<String, Object?>;
  return {
    for (final MapEntry(:key, :value) in photos.entries)
      key: [
        for (final l in (value! as Map)['lights']! as List)
          LightTags((l as Map)['kind']! as String),
        for (final o in (value as Map)['optional']! as List)
          if (((o as Map)['name']! as String).toLowerCase() case final n
              when n.startsWith('window') || n.contains('screen'))
            LightTags(n.startsWith('window') ? 'window' : 'other_light',
                glow: const ['optional']),
      ],
  };
}();

/// [sets]' screens' light words, by the photo each place shows.
Map<ScreenRef, List<LightTags>> lightsOf(
        List<StageSet> sets, List<InputPlace> places) =>
    {
      for (final set in sets)
        for (final screen in set.screens)
          for (final place in places)
            if (place.id == screen.id.value &&
                (photoLights[place.photo.name] ?? const []).isNotEmpty)
              screenRefOf(set.id, screen.id): photoLights[place.photo.name]!,
    };

FigureFacts _withoutLights(FigureFacts f) => FigureFacts(
      name: f.name,
      role: f.role,
      makesSounds: f.makesSounds,
      what: f.what,
      summary: f.summary,
      sizeClass: f.sizeClass,
      tags: [
        for (final t in f.tags)
          if (!t.startsWith('light:') && !t.startsWith('glow:')) t
      ],
      looks: f.looks,
      startScale: f.startScale,
      drawingTitle: f.drawingTitle,
      drawingStyle: f.drawingStyle,
      drawingTechnique: f.drawingTechnique,
      plate: f.plate,
    );

/// The app's request for [prompt] over [input]; without [withLights], the places' light words and
/// the figures' light and glow tags are left out (plan effects-round-2, T3: arm S2u). The
/// cards are dealt from [deck] (default: the shipped card file; plan round-1-variants deals
/// draft cards).
StoryRequestBuild requestOf(StoryInput input, WriterPrompt prompt,
    {Map<String, InputPhoto> photos = const {},
    bool withLights = true,
    CraftDeck? deck}) {
  final material = inputMaterial(input, photos: photos);
  final facts = withLights
      ? material.facts
      : {
          for (final MapEntry(:key, :value) in material.facts.entries)
            key: _withoutLights(value),
        };
  return buildStoryRequest(
    StoryBrief(
      prompt: prompt.text.isEmpty ? null : prompt.text,
      // The harness writes them `Name: words`; rows at its edge.
      ownLines: ownLinesOf(prompt.ownLines),
      tone: prompt.tone,
      genre: prompt.genre,
      seed: prompt.seed,
      stageSets: [for (final s in material.stageSets) s.id],
      figures: material.chosen,
    ),
    deck: deck ?? shippedCraftDeck,
    language: prompt.language,
    stageSets: material.stageSets,
    facts: facts,
    looks: shippedLookChoices,
    effects: shippedLookCatalog.writerEffects,
    lights: withLights ? lightsOf(material.stageSets, input.places) : const {},
  );
}

// ---------------------------------------------------------------------------------------------
// Story types b and c (plan story-types-b-c, Decision 7): the six photos as the family's
// library, one stage set per photo (its live figures placed) and every photo's figures.

/// What a library job is: type b, the picture way with the switch on (the input's own stage
/// set and figures, the rest of the library as candidates), or type c, one idea, one tap
/// (nothing own, the whole library as candidates).
enum LibraryWay { b, c }

/// The library's prompts (Decision 7): German, English, style-led and none, each as type b on
/// the input [ownInput] and as type c.
List<WriterPrompt> libraryPrompts({String ownInput = 'dog-on-a-rug-sideways'}) {
  const texts = [
    ('de', 'de', 'Ein Ritter sucht seinen Hund im Wald'),
    ('en', 'en', 'The elephant and the dog have a picnic'),
    ('style', 'de', 'Bleistift-Ritter und eine dunkle Burg'),
    ('none', 'de', ''),
  ];
  return [
    for (final way in LibraryWay.values)
      for (final (id, language, text) in texts)
        WriterPrompt(
            'library-${way.name}-$id',
            way == LibraryWay.b ? ownInput : 'library-prompt-only',
            language,
            text),
  ];
}

/// The way of a library prompt's id, or null for another prompt.
LibraryWay? libraryWayOf(WriterPrompt prompt) =>
    switch (RegExp(r'^library-([bc])-').firstMatch(prompt.id)?.group(1)) {
      'b' => LibraryWay.b,
      'c' => LibraryWay.c,
      _ => null,
    };

/// Builds a library prompt's request the way the app's `StoryMaterial` does: the pre-selection
/// ([libraryCandidates]) over the library's text facts, the fixed tag words' labels of the
/// story's language as [tagLabels], then [buildStoryRequest] with the candidates as optional.
/// Another prompt gets [requestOf].
StoryRequestBuild libraryRequestOf(
    StoryInput input, WriterPrompt prompt, List<StoryInput> inputs,
    {required Map<String, String> Function(String language) tagLabels}) {
  final way = libraryWayOf(prompt);
  if (way == null) return requestOf(input, prompt);
  final created = DateTime.utc(2026, 12, 19);
  final singles = [
    for (final i in inputs)
      if (i.kind == InputKind.stageSet) i
  ];
  final facts = <FigureRef, FigureFacts>{};
  final lights = <ScreenRef, List<LightTags>>{};
  final sets = <StageSet>[];
  final setCandidates = <StageSetCandidate>[];
  final figureCandidates = <FigureCandidate>[];
  for (final single in singles) {
    final material = inputMaterial(single);
    facts.addAll(material.facts);
    lights.addAll(lightsOf(material.stageSets, single.places));
    final set = material.stageSets.single;
    sets.add(set);
    final photo = single.places.single.photo;
    setCandidates.add(StageSetCandidate(
      stageSet: set,
      summary: photo.analysis.drawing.summary,
      descriptionTags: photo.analysis.drawing.tags.prefixed,
      figureNames: [
        for (final f in single.places.single.placed)
          if (f.name.isNotEmpty) f.name
      ],
    ));
    for (final f in photo.figures) {
      figureCandidates.add(FigureCandidate(
        ref: FigureRef(f.id),
        drawing: DrawingRef(photo.name),
        facts: material.facts[FigureRef(f.id)]!,
        createdAt: created,
        drawingSummary: photo.analysis.drawing.summary,
      ));
    }
  }
  final own = way == LibraryWay.b
      ? sets.where((s) => s.id.value == input.id).toList()
      : <StageSet>[];
  final choice = libraryCandidates(
    prompt: prompt.text,
    figures: figureCandidates,
    stageSets: setCandidates,
    ownStageSets: [for (final s in own) s.id],
    ownFigures: [
      for (final s in own)
        for (final screen in s.screens)
          for (final f in screen.figures) f.figure
    ],
    tagLabels: tagLabels(prompt.language),
  );
  return buildStoryRequest(
    StoryBrief(
      prompt: prompt.text.isEmpty ? null : prompt.text,
      stageSets: [for (final s in own) s.id],
    ),
    deck: shippedCraftDeck,
    language: prompt.language,
    stageSets: own,
    facts: facts,
    optionalStageSets: [for (final c in choice.stageSets) c.stageSet],
    optionalFigures: [for (final c in choice.figures) c.ref],
    looks: shippedLookChoices,
    effects: shippedLookCatalog.writerEffects,
    lights: lights,
  );
}

// ---------------------------------------------------------------------------------------------
// What the live check counts (Decision 15 of script-author; plan writer-looks, Decision 5).

Iterable<TimelineStep> _flat(Iterable<TimelineStep> steps) sync* {
  for (final step in steps) {
    if (step case TogetherStep(:final steps)) {
      yield* _flat(steps);
    } else {
      yield step;
    }
  }
}

/// Per [script]: the scenes (1-based) whose lines say that weather playing in the scene stops
/// without an end step for it afterwards (Decision 15).
List<int> endsMissing(StoryScript script) {
  final missingIn = <int>[];
  for (final (i, scene) in script.scenes.indexed) {
    final steps = _flat([...?scene.travel?.during, ...scene.timeline]).toList();
    // A kind is playing from its step until an end for it (or for all).
    final playing = <EffectId>{};
    var missing = false;
    for (final s in steps) {
      switch (s) {
        case StageEffectStep(:final effect, target: null):
          playing.add(effect);
        case StageEffectEnd():
          playing.removeWhere(s.ends);
        case SayStep(:final text):
          for (final end
              in stageEffectEndsOf(text, shippedLookCatalog.writerEffects)
                  .ends) {
            final ended = playing.where(end.ends).toList();
            if (ended.isEmpty) continue;
            // An end step for it must follow before the scene ends.
            final rest = steps.skip(steps.indexOf(s) + 1);
            if (!rest.any((r) => r is StageEffectEnd && ended.any(r.ends))) {
              missing = true;
            }
          }
        default:
      }
    }
    if (missing) missingIn.add(i + 1);
  }
  return missingIn;
}

/// The staging counts of a written [story] for [request] (plan writer-looks, Decision 5):
/// scenes with a look and with a transition the answer chose; the distinct weathers, seasons
/// and times (scene looks and look steps); the unknown look ids left; glows on optional lights
/// (only a glow step lights them) and on other lights; magic glows (a role or figure glowing in
/// a colour); directed lights, focus and look steps; the toolkit's uses (washes, custom
/// particles) and the needs it left; the story's mood look and season and the variants used.
Map<String, Object?> stagingCounts(StoryScript script, StoryRequest request,
    {Map<String, Object?>? answer}) {
  final weathers = <String>{}, seasons = <String>{}, times = <String>{};
  final variants = <String>{};
  var withLook = 0, glowOptional = 0, glowOtherLights = 0, glowUnknownLight = 0;
  var magicGlows = 0, directed = 0, focus = 0, lookSteps = 0;
  var washes = 0, customParticles = 0, magicParticles = 0;
  final storySeason = script.look.season?.id;
  if (storySeason != null) seasons.add(storySeason);
  final places = {for (final p in request.places) p.ref: p};
  for (final scene in script.scenes) {
    final look = scene.look;
    if (look != SceneLook()) withLook++;
    weathers.add(look.weather.id);
    times.add(look.time.id);
    if (look.season case final s?) seasons.add(s.id);
    for (final v in look.variants.values) {
      variants.add(v.id);
    }
    final lights = switch (scene.backdrop) {
      ScreenBackdrop(:final screen) => places[screen]?.lights ?? const [],
      _ => const <LightTags>[],
    };
    for (final step in _flat([...?scene.travel?.during, ...scene.timeline])) {
      switch (step) {
        case LookStep(:final weather, :final time, :final season):
          lookSteps++;
          if (weather != null) weathers.add(weather.id);
          if (time != null) times.add(time.id);
          if (season != null) seasons.add(season.id);
        case GlowStep(target: LightSourceTarget(:final kind, :final index)):
          final ofKind = [
            for (final l in lights)
              if (_kindWord(l.kind) == kind.id) l
          ];
          if (index >= ofKind.length) {
            if (kind.id != 'sun' && kind.id != 'moon') glowUnknownLight++;
          } else if (ofKind[index].glow.contains('optional')) {
            glowOptional++;
          } else {
            glowOtherLights++;
          }
        case GlowStep(:final colour?) when colour.id.isNotEmpty:
          magicGlows++;
        case LightStep():
          directed++;
        case FocusStep():
          focus++;
        case WashStep():
          washes++;
        case ParticlesStep(kind: ParticlesKind.custom):
          customParticles++;
        case ParticlesStep(kind: ParticlesKind.magic):
          magicParticles++;
        case StageEffectStep(:final variant?):
          variants.add(variant.id);
        default:
      }
    }
  }
  final answered = (answer?['scenes'] as List?) ?? const [];
  return {
    'moodLook': script.look.mood?.id,
    'season': storySeason,
    'opening': _changeText(script.opening),
    'closing': _changeText(script.closing),
    'scenesWithLook': withLook,
    'scenesWithTransition': answered
        .where((s) =>
            s is Map &&
            switch (s['transition']) {
              final String words => words.trim().isNotEmpty,
              final Map<Object?, Object?> m => '${m['kind'] ?? ''}'.isNotEmpty,
              _ => false,
            })
        .length,
    'transitions': [for (final s in script.scenes) _changeText(s.transition)],
    'weathers': weathers.toList()..sort(),
    'seasons': seasons.toList()..sort(),
    'times': times.toList()..sort(),
    'variants': variants.toList()..sort(),
    'unknownLookIdsAfter': unknownLookIds(script, request.looks).length,
    'glowOnOptionalLights': glowOptional,
    'glowOnOtherLights': glowOtherLights,
    'glowOnMissingLights': glowUnknownLight,
    'magicGlows': magicGlows,
    'directedLights': directed,
    'focusSteps': focus,
    'lookSteps': lookSteps,
    'toolkitWashes': washes,
    'toolkitParticles': customParticles,
    'magicParticles': magicParticles,
    'onePlaceNoPrompt': request.brief.prompt == null &&
        request.places.where((p) => !p.optional).length == 1,
  };
}

String _changeText(SceneTransition t) => switch (t) {
      Cut() => 'cut',
      Pan() => 'pan',
      Change(:final kind, :final pace) => '${kind.name}/${pace.name}',
    };

/// A light word as the theater's light kind (`other_light` → `otherLight`).
String _kindWord(String word) => word.replaceAllMapped(
    RegExp(r'_([a-z])'), (m) => m.group(1)!.toUpperCase());

/// The unknown look ids of the first written answer of [calls] (before the repair round), or
/// null when there was none to map.
int? unknownBeforeRepair(List<StoryCall> calls, StoryRequest request) {
  final first = calls
      .where((c) => c.kind == 'story' && c.answer != null)
      .map((c) => c.answer!)
      .firstOrNull;
  if (first == null) return null;
  try {
    final (:script, mapped: _) = mapWrittenStory(llm.readStory(first), request);
    return unknownLookIds(script, request.looks).length;
  } on Object {
    return null;
  }
}

// ---------------------------------------------------------------------------------------------
// The runner.

/// What a run is given.
final class StoryEvalConfig {
  StoryEvalConfig({
    required this.apiKey,
    required this.models,
    required this.prompts,
    required this.flows,
    this.budgetUsd = 0.5,
    this.concurrency = 4,
    this.promptShards = 1,
    this.out = writerOut,
    this.completionTimeout = const Duration(seconds: 240),
    this.request,
    this.audience = 'child',
    this.first,
    this.send,
    this.author,
  });

  final String apiKey;

  /// The audience every request goes out under (plan audience-setting): its preamble.
  final String audience;
  final List<String> models;
  final List<WriterPrompt> prompts;
  final List<Flow> flows;
  final double budgetUsd;
  final int concurrency;

  /// Into how many shards a model's prompts are split, each on its own worker and client.
  final int promptShards;
  final String out;

  /// The client's timeout around a send (a transport that waits on rate limits needs longer;
  /// plan free-scan-model-spike).
  final Duration completionTimeout;

  /// Builds a prompt's request instead of [requestOf] (the story types that take from the
  /// library, [libraryRequestOf]).
  final StoryRequestBuild Function(StoryInput input, WriterPrompt prompt)?
      request;

  /// Changes the writer's first request of a job before the gateway gets it (plan
  /// round-1-variants: a `plan` field first in a copy of the schema). A repair is the app's.
  final AiRequest Function(AiRequest request)? first;

  /// Changes every request as it goes to the provider, the audience's preamble already in
  /// its instructions (plan round-1-variants: the preamble under test).
  final AiRequest Function(AiRequest request)? send;

  /// The writer on the run's gateway instead of the app's `OpenRouterScriptAuthor` (plan
  /// round-1-variants: the full-length test's stager, which the length limit doesn't stop).
  final ScriptAuthor Function(AiGateway gateway)? author;
}

/// One send of a job.
final class StoryCall {
  StoryCall(this.kind, this.latencyMs, this.record, this.failure, this.answer,
      this.costUsd);

  /// `story`, `change`, `repair`.
  final String kind;
  final int latencyMs;
  final CallRecord record;

  /// The failure's type name, or null.
  final String? failure;
  final Map<String, Object?>? answer;
  final double? costUsd;

  Map<String, Object?> toJson() => {
        'kind': kind,
        'latencyMs': latencyMs,
        'costUsd': costUsd,
        'answeredBy': record.answeredBy,
        'provider': record.provider,
        'finishReason': record.finishReason,
        'inputTokens': record.inputTokens,
        'outputTokens': record.outputTokens,
        'reasoningTokens': record.reasoningTokens,
        'failure': failure,
        'error': record.errorMessage,
        'providerError': record.providerError,
        'answer': answer,
      };
}

/// One job's outcome: a model writing (or changing) one prompt's story.
final class StoryJob {
  StoryJob(this.model, this.prompt, this.flow);

  final String model;
  final WriterPrompt prompt;
  final Flow flow;
  final calls = <StoryCall>[];
  AuthoredStory? story;
  String? failure;
  List<String> problems = const [];
  String? scriptPath;

  /// Change round: scenes asked to change, scenes not asked that stayed identical / changed.
  int? requested, unchangedKept, unchangedChanged;

  /// The library's candidates offered and those the story used (plan story-types-b-c), and
  /// the request's input text in characters.
  int? offeredFigures, offeredStageSets, usedFigures, usedStageSets;
  int? inputCharacters;

  /// The request the job was written for (its looks and lights; plan writer-looks).
  StoryRequest? request;

  String get key => '$model|${prompt.id}|${flow.name}';

  double get costUsd => calls.fold<double>(0, (s, c) => s + (c.costUsd ?? 0));

  bool get valid => story != null;

  Map<String, Object?> toJson() {
    final script = story?.script;
    final request = this.request;
    return {
      'model': model,
      'prompt': prompt.id,
      'input': prompt.input,
      'language': prompt.language,
      'flow': flow.name,
      if (prompt.tone != null) 'tone': prompt.tone,
      if (prompt.genre != null) 'genre': prompt.genre,
      if (prompt.seed != null) 'seed': prompt.seed,
      if (prompt.variant != null) 'variant': prompt.variant,
      if (prompt.text.isEmpty) 'noPrompt': true,
      if (prompt.ownLines.isNotEmpty) 'ownLines': prompt.ownLines.length,
      'formatVersion': storyLlmFormatVersion,
      'failure': failure,
      'problems': problems,
      'valid': valid,
      'sends': calls.length,
      'repaired': calls.any((c) => c.kind == 'repair'),
      'costUsd': costUsd,
      'latencyMs': calls.fold<int>(0, (s, c) => s + c.latencyMs),
      'title': story?.title,
      if (story != null) 'audience': story!.audience.id,
      'scenes': script?.scenes.length,
      'estimatedSeconds':
          script == null ? null : estimateLength(script).inMilliseconds / 1000,
      'look': script?.style.name,
      'mood': script?.mood.name,
      'answeredMood': story?.answer['mood'],
      'answeredLook': story?.answer['look'],
      'needs': story?.needs,
      'asked': switch (story) { final s? => askedJson(s.asked), null => null },
      'takenFromBackground': story?.takenFromBackground.length,
      'endsMissing': script == null ? null : endsMissing(script),
      'unknownLookIdsBefore':
          request == null ? null : unknownBeforeRepair(calls, request),
      'staging': script == null || request == null
          ? null
          : stagingCounts(script, request, answer: story?.answer),
      'script': scriptPath,
      'requested': requested,
      'unchangedKept': unchangedKept,
      'unchangedChanged': unchangedChanged,
      'inputCharacters': inputCharacters,
      'offeredFigures': offeredFigures,
      'offeredStageSets': offeredStageSets,
      'usedFigures': usedFigures,
      'usedStageSets': usedStageSets,
      'outputTokens': calls.fold<int>(0, (s, c) => s + c.record.outputTokens),
      'reasoningTokens':
          calls.fold<int>(0, (s, c) => s + (c.record.reasoningTokens ?? 0)),
    };
  }
}

/// A send the run's budget doesn't cover any more.
final class BudgetReached implements Exception {
  const BudgetReached();
}

final class _Consent implements ConsentCheck {
  const _Consent();

  @override
  Future<bool> hasCurrentConsent() async => true;
}

final class _Key implements KeyStore {
  const _Key(this._key);

  final String _key;

  @override
  Future<String?> read() async => _key;

  @override
  Future<void> write(String key) => throw UnsupportedError('read only');

  @override
  Future<void> delete() => throw UnsupportedError('read only');
}

final class _Model implements ModelChoice {
  const _Model(this.model);

  final String model;

  @override
  Future<String> modelFor(AiModelSlot slot) async => model;
}

/// The app's gateway with the job's rewrites applied to each request, and each send recorded
/// into [calls] with the run's budget held (side by side, each send reserves a rough cost first):
/// [before] and [after] are the hooks of the gateway's provider ([SendHooks]), since the
/// gateway's one repair (plan provider-port) sends inside one `complete`.
final class _RecordingGateway implements AiGateway {
  _RecordingGateway(this._client, this._reserve, this._settle, this._first);

  final AiRequest Function(AiRequest request)? _first;

  late final AiGateway inner;
  final RecordingClient _client;
  final double? Function(AiRequest) _reserve;
  final void Function(double reserved, double? cost, CallRecord) _settle;
  List<StoryCall> calls = [];
  final _reserved = <AiRequest, ({double reserve, Stopwatch watch})>{};

  /// The current job's [WriterPrompt.rewrites] and [WriterPrompt.instructionRewrites].
  List<({String from, String to})> rewrites = const [];
  List<({String from, String to})> instructionRewrites = const [];

  static String kindOf(AiRequest request) => switch (request.instructions) {
        final i when i.contains(repairTask) || i.contains(repairChangeTask) =>
          'repair',
        final i when i.contains(changeTask) => 'change',
        _
            when request.parts
                .whereType<AiText>()
                .any((p) => p.text.contains('\n\nYour answer:\n')) =>
          'repair',
        _ => 'story',
      };

  @override
  Future<AiResult> complete(AiRequest original) {
    final rewritten = rewriteRequest(original, rewrites,
        strict: kindOf(original) == 'story', instructions: instructionRewrites);
    final first = _first;
    return inner.complete(first != null && kindOf(original) == 'story'
        ? first(rewritten)
        : rewritten);
  }

  /// A repair the gateway sends inside `complete`, with the job's rewrites (not strict: they
  /// were checked on the first request); any other request as it is.
  AiRequest rewriteRepair(AiRequest request) => kindOf(request) == 'repair'
      ? rewriteRequest(request, rewrites, instructions: instructionRewrites)
      : request;

  /// Before a send: reserves its rough cost, or throws [BudgetReached].
  void before(AiRequest request) {
    final reserve = _reserve(request);
    if (reserve == null) throw const BudgetReached();
    _reserved[request] = (reserve: reserve, watch: Stopwatch()..start());
  }

  /// After a send: settles what it cost and records it.
  void after(AiRequest request, AiResult? result, AiFailure? failure) {
    final held = _reserved.remove(request);
    if (held == null) return;
    held.watch.stop();
    final record = _client.last;
    final cost = record.costUsd ?? result?.usage.costUsd;
    _settle(held.reserve, cost, record);
    calls.add(StoryCall(kindOf(request), held.watch.elapsedMilliseconds, record,
        failure?.runtimeType.toString(), result?.json, cost));
  }

  @override
  Future<CostEstimate?> estimate(AiRequest request) => inner.estimate(request);
}

/// The inputs by id.
Map<String, StoryInput> inputsById(List<StoryInput> inputs) =>
    {for (final i in inputs) i.id: i};

/// Runs the jobs and writes sends, scripts and results. Returns the jobs.
Future<List<StoryJob>> runStoryEvaluation(StoryEvalConfig config,
    {required List<StoryInput> inputs,
    required RecordingClient Function() http,
    Map<String, InputPhoto> photos = const {},
    void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final byId = inputsById(inputs);
  final prices = <String, AiModelInfo>{};
  final listing = OpenAiCompatibleProvider(http: http());
  try {
    for (final model in await listing.models()) {
      prices[model.id] = model;
    }
  } on AiFailure catch (failure) {
    say('Model list unavailable (${failure.runtimeType}); costs from usage only');
  } finally {
    listing.close();
  }
  var spent = 0.0;
  var reserved = 0.0;
  final jobs = <StoryJob>[];

  Future<void> runModel(String model, List<WriterPrompt> prompts) async {
    final client = http();
    final price = prices[modelIdOf(model)];
    final gateway = _RecordingGateway(
      client,
      (request) {
        final text = request.instructions.length +
            request.parts
                .whereType<AiText>()
                .fold<int>(0, (n, p) => n + p.text.length);
        final reserve = price == null
            ? 0.0
            : text / 3 * price.promptUsdPerToken +
                4000 * price.completionUsdPerToken;
        if (spent + reserved + reserve > config.budgetUsd) return null;
        reserved += reserve;
        return reserve;
      },
      (reserve, cost, record) {
        reserved -= reserve;
        spent += cost ??
            (price == null
                ? 0
                : record.inputTokens * price.promptUsdPerToken +
                    record.outputTokens * price.completionUsdPerToken);
      },
      config.first,
    );
    gateway.inner = PolicyGateway(
      consent: const _Consent(),
      keys: _Key(config.apiKey),
      models: _Model(modelIdOf(model)),
      audience: FixedAudience(AudienceRules(AiAudience(config.audience))),
      provider: SendHooks(
          OpenAiCompatibleProvider(
              http: client,
              completionTimeout: config.completionTimeout,
              reasoningEffort: (_, __) async => effortOf(model)),
          transform: (request) {
        final rewritten = gateway.rewriteRepair(request);
        return config.send?.call(rewritten) ?? rewritten;
      }, before: gateway.before, after: gateway.after),
    );
    final author =
        config.author?.call(gateway) ?? OpenRouterScriptAuthor(gateway);

    Future<void> run(StoryJob job, Future<AuthoredStory> Function() write,
        {StoryScript? before, Set<String> asked = const {}}) async {
      jobs.add(job);
      gateway
        ..calls = job.calls
        ..rewrites = job.prompt.rewrites
        ..instructionRewrites = job.prompt.instructionRewrites;
      final stale = File(scriptFile(config.out, job));
      if (stale.existsSync()) stale.deleteSync();
      try {
        final story = await write();
        job.story = story;
        job.scriptPath = writeScript(config.out, job, story);
        if (before != null) {
          final after = {for (final s in story.script.scenes) s.id: s};
          var kept = 0, moved = 0;
          for (final scene in before.scenes) {
            if (asked.contains(scene.id)) continue;
            if (identical(after[scene.id], scene)) {
              kept++;
            } else {
              moved++;
            }
          }
          job
            ..requested = asked.length
            ..unchangedKept = kept
            ..unchangedChanged = moved;
        }
        say('$model · ${job.prompt.id} · ${job.flow.name}: '
            '${story.script.scenes.length} scenes, ${story.sends} sends, '
            'look ${story.script.style.name}, mood ${story.script.mood.name}, '
            'weathers ${{
          for (final s in story.script.scenes) s.look.weather.id
        }}, '
            'ends missing ${endsMissing(story.script)}, '
            '\$${job.costUsd.toStringAsFixed(4)}');
      } on AuthorProblem catch (problem) {
        job.failure = problem.runtimeType.toString();
        job.problems = switch (problem) {
          AuthorInvalid(:final issues, :final problems) => [
              ...problems,
              for (final i in issues) '${i.kind.name} (scene ${i.scene})',
            ],
          AuthorOwnLinesLost(:final lost) => [for (final l in lost) l.text],
          AuthorAiFailed(:final problem) => [problem.name],
          AuthorUnsuitableRequest(:final findings) => [
              for (final f in findings) 'unsuitable request: ${f.kind}',
            ],
          AuthorUnsuitableAnswer(:final words) => [
              'unsuitable answer: ${words.length} words',
            ],
        };
        say('$model · ${job.prompt.id} · ${job.flow.name}: ${job.failure} '
            '${job.problems.take(3).join('; ')}');
      } on BudgetReached {
        job.failure = 'skipped: budget';
      } on TypeError catch (error) {
        // An answer with a value of the wrong type is recorded, not a crash of the run.
        job.failure = 'malformed answer: $error';
      } finally {
        // Written job by job, so an interrupted run keeps what it paid for.
        writeRaw(config.out, job);
        mergeResults(config.out, [job]);
      }
    }

    try {
      for (final prompt in prompts) {
        final input = byId[prompt.input]!;
        final StoryRequest request;
        switch (config.request?.call(input, prompt) ??
            requestOf(input, prompt, photos: photos)) {
          case StoryRequestReady(request: final ready):
            request = ready;
          case StoryRequestTooMuch(:final characters):
            final job = StoryJob(model, prompt, Flow.write)
              ..failure = 'too much material: $characters characters';
            jobs.add(job);
            mergeResults(config.out, [job]);
            continue;
        }
        final written = StoryJob(model, prompt, Flow.write)
          ..inputCharacters = request.inputText.length
          ..request = request;
        if (request.hasOptional) {
          written
            ..offeredFigures = request.figures.where((f) => f.optional).length
            ..offeredStageSets = {
              for (final p in request.places)
                if (p.optional) p.stageSet.id
            }.length;
        }
        await run(written, () => author.write(request));
        final story = written.story;
        if (story != null && request.hasOptional) {
          final used = usedOptional(story.script, request);
          written
            ..usedFigures = used.figures.length
            ..usedStageSets = used.stageSets.length;
          mergeResults(config.out, [written]);
        }
        if (!config.flows.contains(Flow.change) ||
            story == null ||
            prompt.changes.isEmpty) {
          continue;
        }
        final scenes = story.script.scenes;
        final changes = [
          for (final c in prompt.changes)
            ChangeRequest(
                c.at == 'first' ? scenes.first.id : scenes.last.id, c.request),
        ];
        await run(
            StoryJob(model, prompt, Flow.change)..request = request,
            () => author.change(request, story.script, changes,
                title: story.title),
            before: story.script,
            asked: {for (final c in changes) c.scene!});
      }
    } finally {
      client.close();
    }
  }

  final shards =
      math.max(1, math.min(config.promptShards, config.prompts.length));
  final queue = [
    for (final model in config.models)
      for (var s = 0; s < shards; s++)
        (
          model,
          [
            for (var i = s; i < config.prompts.length; i += shards)
              config.prompts[i],
          ]
        ),
  ];
  Future<void> worker() async {
    while (queue.isNotEmpty) {
      final (model, prompts) = queue.removeAt(0);
      await runModel(model, prompts);
    }
  }

  await Future.wait([
    for (var i = 0; i < math.min(config.concurrency, queue.length); i++)
      worker(),
  ]);
  say('Spent in this run: \$${spent.toStringAsFixed(4)}');
  return jobs;
}

/// Writes [job]'s sends and answers (no key, no request text: the dry run rebuilds it).
void writeRaw(String out, StoryJob job) {
  final file = File(
      '$out/raw/${modelSlug(job.model)}/${job.prompt.id}-${job.flow.name}.json');
  file.createSync(recursive: true);
  file.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    ...job.toJson(),
    'promptText': job.prompt.text,
    'callLog': [for (final c in job.calls) c.toJson()],
  }));
}

/// Where [job]'s script goes.
String scriptFile(String out, StoryJob job) =>
    '$out/scripts/${modelSlug(job.model)}/${job.prompt.id}-${job.flow.name}.story.json';

/// Writes [story] in the storage format (the developer player loads it).
String writeScript(String out, StoryJob job, AuthoredStory story) {
  final path = scriptFile(out, job);
  final now = DateTime.utc(2026, 12, 19);
  final stored = Story(
    id: StoryId('${modelSlug(job.model)}-${job.prompt.id}-${job.flow.name}'),
    title: story.title.isEmpty ? job.prompt.id : story.title,
    language: story.language,
    createdAt: now,
    updatedAt: now,
    tags: [
      'model:${job.model}',
      'flow:${job.flow.name}',
      'prompt:${job.prompt.id}',
      if (job.prompt.tone case final t?) 'tone:$t',
      if (job.prompt.genre case final g?) 'genre:$g',
      if (job.prompt.seed case final s?) 'seed:$s',
    ],
    content: ScriptedStory(story.script),
  );
  File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(
        const JsonEncoder.withIndent(' ').convert(encodeStory(stored)));
  return path;
}

/// Merges [jobs] into `results.json` (one entry per job key; a rerun replaces its entry).
void mergeResults(String out, List<StoryJob> jobs) {
  final file = File('$out/results.json');
  final results = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map<String, Object?>)
      : <String, Object?>{};
  for (final job in jobs) {
    results[job.key] = job.toJson();
  }
  final sorted = Map.fromEntries(
      results.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(sorted));
  // What the AI asked for in every job so far (plan ai-wishes-and-test-stories): each later
  // live check's evaluation section gets this table.
  File('$out/wishes.md').writeAsStringSync(wishesTable({
    for (final MapEntry(:key, :value) in sorted.entries)
      if (value is Map<String, Object?> && value['asked'] != null)
        key: askedOf(value['asked']),
  }));
}
