// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;

import '../../library/library_model.dart' show OwnLine, StoryBrief;
import '../../script/script.dart';
import '../../stage_sets/stage_sets_model.dart'
    show
        PlacedFigure,
        PlacedFigureId,
        PlateScreenBase,
        ScreenDirection,
        ScreenId,
        StageRole,
        StageScreen,
        StageSet,
        StageSetId,
        screenRefOf;
import 'effect_menu_text.dart';
import 'look_choices_text.dart';
import 'play_commission_source.dart' show askedLines;
import 'required_cast.dart';
import 'sent_texts.dart';
import '../../playwright/playwright_model.dart'
    show
        CardPicks,
        CraftCard,
        CraftDeck,
        FactDeck,
        ToneLooks,
        dealCards,
        saidByOf;

part 'story_request_text.dart';

/// The longest input text a request may carry, in characters: with the writer's longest
/// instructions (9,809 with the staging part, the effect rules and the shadow sentence of plan
/// shadows, the change task's; plan
/// effects-round-2, T10) it stays under the gateway's 22,000-character limit (`writing/data`
/// checks the sum in a test). The evals' largest requests measure about 11,100 with the looks
/// (about 1,270, at most [lookChoicesCap]) and the effect menu (about 1,215 since plan shadows,
/// at most [effectMenuCap]); the library's candidates fill what is left. 11,000 (with a gateway
/// limit of 20,000) until plan effects-round-2, whose effect menu and rules grew the request;
/// the whole library of six photos (14,500) is too much: the family picks fewer.
const maxStoryInputCharacters = 12000;

/// The place id of an empty paper stage (a scene that plays on no screen).
const paperPlace = 'paper';

/// What the writer knows of a library figure, as text only (plan script-author, Decision 3):
/// never an image, never the drawing's id. Built by `writing/data` from `drawings`'
/// `FigureCatalog`; tags in English as the AI scan stores them (`kind:animal`).
final class FigureFacts {
  FigureFacts({
    this.name,
    this.role = StageRole.actor,
    this.makesSounds = true,
    this.what,
    this.summary,
    this.sizeClass,
    List<String> tags = const [],
    this.looks,
    this.startScale = 1,
    this.drawingTitle,
    List<String> drawingStyle = const [],
    List<String> drawingTechnique = const [],
    this.plate = false,
    this.light,
    List<String> glow = const [],
  })  : tags = List.unmodifiable(tags),
        drawingStyle = List.unmodifiable(drawingStyle),
        drawingTechnique = List.unmodifiable(drawingTechnique),
        glow = List.unmodifiable(glow);

  /// The family's name for it; null while unnamed.
  final String? name;

  /// Its default role (the stage role it starts with when placed).
  final StageRole role;
  final bool makesSounds;

  /// What it is, in a few words ("rabbit"), and a short description, in the scan's language.
  final String? what;
  final String? summary;

  /// How big it is in its own world (`tiny` … `huge`).
  final String? sizeClass;

  /// Its description's tags (`category:word`) and the family's own tags.
  final List<String> tags;

  /// How it is drawn: `left`, `right` (a side view looking that way), `front` or `top`.
  final String? looks;

  /// The size it starts at when it comes on stage without a placement (from its size class).
  final double startScale;

  /// The title of the drawing it was cut out of.
  final String? drawingTitle;

  /// The `style:` and `technique:` words of its drawing (Decision 13: the look per story).
  final List<String> drawingStyle;
  final List<String> drawingTechnique;

  /// Whether it is a background plate (a screen's base), not a figure to cast.
  final bool plate;

  /// Its light word (`lamp`, `window`, …; plan glow-tags): it glows by itself; null for none.
  final String? light;

  /// Its glow words: `optional` (it glows only when a step says so) and a colour hint.
  final List<String> glow;
}

/// A place a scene can play on: a screen of a chosen stage set, by its opaque [alias] (`p1` …).
/// An [optional] place is a screen of a stage set the pre-selection offered from the library
/// (plan story-types-b-c): the writer uses it only when it fits.
final class StoryPlace {
  const StoryPlace(this.alias, this.stageSet, this.screen, this.number,
      {this.optional = false, this.lights = const []});

  final String alias;
  final StageSet stageSet;
  final StageScreen screen;
  final bool optional;

  /// The screen's light sources in the stage's order (its plate's, then its light figures;
  /// plan lights-and-toolkit): what a lighting step names by kind and number.
  final List<LightTags> lights;

  /// The screen's place in its stage set's path, 1 first.
  final int number;

  /// The time of day the picture's sky suggests ([skyTimeHint] of its [lights]).
  LookId? get skyTime => skyTimeHint([for (final l in lights) l.kind]);

  /// How the story refers to it (ADR-0022).
  ScreenRef get ref => screenRefOf(stageSet.id, screen.id);

  /// The direction the camera pans or a travel goes into this screen from the one before; null
  /// for the first screen.
  StageDirection? get wayIn => switch (screen.way?.toward) {
        null => null,
        ScreenDirection.left => StageDirection.left,
        ScreenDirection.right => StageDirection.right,
        ScreenDirection.up => StageDirection.up,
        ScreenDirection.down => StageDirection.down,
      };

  /// The screens a travel into this screen scrolls (its way's loop), 2 without one.
  int get travelScreens => switch (screen.way?.loopScreens) {
        final n? when n > 0 => n,
        _ => 2,
      };
}

/// A figure the story may cast, by its opaque [alias] (`f1` …): the family's chosen figures and
/// the figures placed in the chosen stage sets; [optional] ones the pre-selection offered from
/// the library (or that stand on an offered stage set; plan story-types-b-c), which the writer
/// casts only when they fit.
final class StoryFigure {
  const StoryFigure(this.alias, this.ref, this.facts, {this.optional = false});

  final String alias;
  final FigureRef ref;
  final bool optional;

  /// Null when the library has no facts for it (a figure deleted since it was placed).
  final FigureFacts? facts;
}

/// A placed figure painted into its screen (fixed and silent) that a story casts: the review
/// asks before it takes it out of the background (Decision 8, plan prompt-screen).
final class BackgroundFigure {
  const BackgroundFigure(this.stageSet, this.screen, this.placed, this.figure);

  final StageSetId stageSet;
  final ScreenId screen;
  final PlacedFigureId placed;
  final FigureRef figure;

  @override
  bool operator ==(Object other) =>
      other is BackgroundFigure &&
      other.stageSet == stageSet &&
      other.screen == screen &&
      other.placed == placed &&
      other.figure == figure;

  @override
  int get hashCode => Object.hash(stageSet, screen, placed, figure);
}

/// What the writer is asked (text only, Decision 3): the family's wish and the chosen stage sets
/// and figures with their opaque ids. Built by [buildStoryRequest]; the same request serves the
/// first send, a change round and the repair (the ids stay the same).
final class StoryRequest {
  StoryRequest._({
    required this.brief,
    required this.language,
    required this.ownLines,
    required this.tone,
    required this.genre,
    required this.seed,
    required List<StoryPlace> places,
    required List<StoryFigure> figures,
    required Map<FigureRef, FigureFacts> plates,
    required this.looks,
    required this.effects,
    required CraftDeck deck,
    required this.factDeck,
    required this.factSeed,
  })  : places = List.unmodifiable(places),
        figures = List.unmodifiable(figures),
        _plates = Map.unmodifiable(plates),
        _deck = deck;

  /// The deck the cards were dealt from: it knows what a card says to an audience.
  final CraftDeck _deck;

  /// The fact cards the story's facts are dealt from (plan fact-cards), and the seed of that
  /// deal: one request deals the same facts every time it is asked (the cost estimate and the
  /// write), another request for the same brief may deal others. The facts go to the
  /// playwright only (`commissionOf`): [describe] holds none.
  final FactDeck factDeck;
  final int factSeed;

  /// This request as a story for [audience] is written: its tone, genre and idea say what
  /// they say to that audience, with their device notes ([CraftDeck.cardFor]; plan new-cards,
  /// Decision 14), so the stager and the single-call writer read what the playwright reads.
  /// A request whose input would pass [limit] with those texts stays as it is (the cards'
  /// common texts; the playwright still reads the audience's from the deck). Asking again,
  /// for any audience, changes nothing.
  StoryRequest forAudience(String audience,
      {int limit = maxStoryInputCharacters}) {
    final told = StoryRequest._(
      brief: brief,
      language: language,
      ownLines: ownLines,
      tone: tone == null ? null : _deck.cardFor(tone!, audience),
      genre: genre == null ? null : _deck.cardFor(genre!, audience),
      seed: seed == null ? null : _deck.cardFor(seed!, audience),
      places: places,
      figures: figures,
      plates: _plates,
      looks: looks,
      effects: effects,
      deck: _deck,
      factDeck: factDeck,
      factSeed: factSeed,
    );
    return told.inputText.length <= limit ? told : this;
  }

  final StoryBrief brief;

  /// The story's language (`de` or `en`, Decision 12): every text is written in it.
  final String language;
  final List<OwnLine> ownLines;

  final CraftCard? tone;
  final CraftCard? genre;
  final CraftCard? seed;
  final List<StoryPlace> places;
  final List<StoryFigure> figures;

  /// The facts of the screens' plates, read for the drawings' look only.
  final Map<FigureRef, FigureFacts> _plates;

  /// The looks the writer may name (plan writer-looks, Decision 1), from the theater's
  /// definitions through the `LookVocabulary` port; [LookChoices.none] without one.
  final LookChoices looks;

  /// The effects the writer may name and the mapper reads (plan effects-round-2, T10), from the
  /// theater's definitions through the `LookVocabulary` port; [EffectVocabulary.empty] without
  /// one (then no effect resolves and every effect is a wish).
  final EffectVocabulary effects;

  /// The looks the [tone] starts from; null without a tone (or one this version doesn't know).
  ToneLooks? get startLooks => tone?.looks;

  /// The mood the tone sets (the spike's table); null = the writer picks it.
  StoryMood? get mood => tone?.mood;

  /// The place with [alias]; null for an unknown one (and for [paperPlace]).
  StoryPlace? place(String alias) =>
      places.where((p) => p.alias == alias).firstOrNull;

  /// The figure with [alias]; null for an unknown one.
  StoryFigure? figure(String alias) =>
      figures.where((f) => f.alias == alias).firstOrNull;

  /// The alias of the library figure [ref]; null when the request doesn't hold it.
  String? aliasOf(FigureRef ref) =>
      figures.where((f) => f.ref == ref).firstOrNull?.alias;

  /// The place a [ScreenRef] names; null when no chosen stage set has it.
  StoryPlace? placeOf(ScreenRef ref) =>
      places.where((p) => p.ref == ref).firstOrNull;

  /// Whether the request offers anything optional from the library.
  bool get hasOptional =>
      places.any((p) => p.optional) || figures.any((f) => f.optional);

  /// Every text of the family's this request carries to the writer (the privacy filter's
  /// blocked words, ADR-0029): the prompt, the own lines, each figure's facts, each stage set's
  /// title, setting and tags, each placed figure's name, description and tags, and the facts
  /// of the screens' plates. Kept beside [describe], which sends them.
  Iterable<String> get familyTexts sync* {
    Iterable<String> factsTexts(FigureFacts facts) => [
          facts.name,
          facts.what,
          facts.summary,
          facts.drawingTitle,
          facts.looks,
          facts.light,
          ...facts.tags,
          ...facts.glow,
        ].nonNulls;
    if (brief.prompt case final prompt?) yield prompt;
    for (final line in ownLines) {
      for (final figure in line.speaker.figures) {
        yield figure.name;
      }
      yield line.text;
    }
    for (final figure in figures) {
      if (figure.facts case final facts?) yield* factsTexts(facts);
    }
    for (final place in places) {
      final set = place.stageSet;
      yield* [set.title, set.setting].nonNulls;
      yield* set.tags;
      for (final placed in place.screen.figures) {
        yield* [placed.name, placed.description].nonNulls;
        yield* placed.tags;
      }
    }
    for (final facts in _plates.values) {
      yield* factsTexts(facts);
    }
  }

  /// Every text of the family's this request carries, labelled with its place (plan
  /// language-check): the same texts as [familyTexts], each with its [SentTextKind] and ref, so
  /// the gateway's word check can say where a word was found. A figure's facts are labelled
  /// with the figure (its page edits them), a stage set's setting, tags and placed figures with
  /// the stage set; the plates' facts with their figure. The modifiers are the app's own texts.
  Iterable<SentText> get sentTexts sync* {
    Iterable<SentText> factsTexts(FigureRef ref, FigureFacts facts) => [
          for (final text in [
            facts.name,
            facts.what,
            facts.summary,
            facts.drawingTitle,
            facts.looks,
            facts.light,
            ...facts.tags,
            ...facts.glow,
          ].nonNulls)
            (kind: SentTextKind.figureName, ref: ref.id, text: text),
        ];
    if (brief.prompt case final prompt?) {
      yield (kind: SentTextKind.prompt, ref: null, text: prompt);
    }
    for (final (i, line) in ownLines.indexed) {
      yield (
        kind: SentTextKind.ownLine,
        ref: '$i',
        text: [
          for (final figure in line.speaker.figures) figure.name,
          line.text,
        ].join(': '),
      );
    }
    for (final figure in figures) {
      if (figure.facts case final facts?) {
        yield* factsTexts(figure.ref, facts);
      }
    }
    final named = <StageSetId>{};
    for (final place in places) {
      final set = place.stageSet;
      if (named.add(set.id)) {
        if (set.title case final title?) {
          yield (
            kind: SentTextKind.stageSetName,
            ref: set.id.value,
            text: title
          );
        }
        for (final text in [set.setting, ...set.tags].nonNulls) {
          yield (
            kind: SentTextKind.stageSetDescription,
            ref: set.id.value,
            text: text
          );
        }
      }
      for (final placed in place.screen.figures) {
        for (final text
            in [placed.name, placed.description, ...placed.tags].nonNulls) {
          yield (
            kind: SentTextKind.stageSetDescription,
            ref: set.id.value,
            text: text
          );
        }
      }
    }
    for (final MapEntry(:key, :value) in _plates.entries) {
      yield* factsTexts(key, value);
    }
  }

  /// The request's input as text (the writer's user message): the places, the figures, the
  /// drawings' look and the family's wish. With [only] (a follow-up on a story: a change round,
  /// a repair), the places and figures the story uses in full and the others by id and name, so
  /// a large choice still fits next to the story.
  String describe({({Set<String> places, Set<String> figures})? only}) =>
      _describe(this, only);

  /// The stager's sheet (plan writer-pipeline): the places, the figures, the drawings' look and
  /// the look and effect vocabularies as [describe] gives them, without what only a playwright
  /// reads (the figures' tags, the placements' descriptions, the family's wish, the cards'
  /// texts), and the staging wish instead. A figure in [brief] is listed without its
  /// description; [only] narrows as in [describe].
  String describeForStage(
          {({Set<String> places, Set<String> figures})? only,
          Set<String> brief = const {}}) =>
      _describe(this, only, stage: true, brief: brief);

  /// [describeForStage] in its sections.
  RequestSections stageSections(
          {({Set<String> places, Set<String> figures})? only,
          Set<String> brief = const {}}) =>
      _sections(this, only, stage: true, brief: brief);

  /// The full input text ([describe] without a narrowing).
  late final String inputText = describe();
}

/// What [buildStoryRequest] made: a request, or too much material for one request.
sealed class StoryRequestBuild {
  const StoryRequestBuild();
}

final class StoryRequestReady extends StoryRequestBuild {
  const StoryRequestReady(this.request);

  final StoryRequest request;
}

/// The chosen stage sets and figures don't fit one request ([characters] over [limit]): the
/// family picks fewer (plan prompt-screen shows it).
final class StoryRequestTooMuch extends StoryRequestBuild {
  const StoryRequestTooMuch(this.characters, this.limit);

  final int characters;
  final int limit;
}

/// The request for [brief] in [language] over the chosen [stageSets] (the brief's, as stored
/// now, in its order; gone ones left out) and the library's [facts] of every figure they hold
/// and the brief names (plan script-author, Decision 3). The places are the stage sets' screens
/// in path order (`p1` …); the figures (`f1` …) are the brief's chosen figures first (one
/// without facts, gone from the library, left out), then the figures placed in the stage sets,
/// each library figure once. Modifier ids this version doesn't
/// know are left out of the request (the brief keeps them). The story's facts are dealt from
/// [factDeck] with [factSeed] when its play is commissioned (plan fact-cards); without a deck,
/// none.
///
/// [storyFigures] (what a written story casts beyond the brief) count as chosen. The library's
/// candidates follow (plan story-types-b-c, Decision 4): first the
/// [optionalStageSets] (each with its screens and the figures on them), then the
/// [optionalFigures] (with facts), in their order, each added whole while the input stays
/// within [limit] and left out otherwise; they are marked optional. Too much is only the
/// family's own material over the limit.
StoryRequestBuild buildStoryRequest(
  StoryBrief brief, {
  required String language,
  required List<StageSet> stageSets,
  required Map<FigureRef, FigureFacts> facts,
  List<FigureRef> storyFigures = const [],
  List<StageSet> optionalStageSets = const [],
  List<FigureRef> optionalFigures = const [],
  required CraftDeck deck,
  FactDeck? factDeck,
  int factSeed = 0,
  LookChoices? looks,
  EffectVocabulary? effects,
  Map<ScreenRef, List<LightTags>> lights = const {},
  int limit = maxStoryInputCharacters,
}) {
  // What the story is dealt (ADR-0038): an id the deck doesn't hold stays in the brief and
  // is left out of the request.
  final dealt = dealCards(
      CardPicks(tone: brief.tone, genre: brief.genre, idea: brief.seed), deck);
  final refs = <FigureRef>{
    // A chosen figure the library no longer has is left out; a placed one stays (its
    // placement names it and the flat image shows it).
    for (final ref in [...brief.figures, ...storyFigures])
      if (facts.containsKey(ref)) ref,
    for (final set in stageSets)
      for (final screen in set.screens)
        for (final placed in screen.figures) placed.figure,
  };
  StoryRequest requestOf(List<StageSet> extraSets, List<FigureRef> extraRefs) {
    final places = <StoryPlace>[
      for (final (sets, optional) in [(stageSets, false), (extraSets, true)])
        for (final set in sets)
          for (final (i, screen) in set.screens.indexed)
            StoryPlace('p?', set, screen, i + 1,
                optional: optional,
                lights: lights[screenRefOf(set.id, screen.id)] ?? const []),
    ];
    final numbered = [
      for (final (i, p) in places.indexed)
        StoryPlace('p${i + 1}', p.stageSet, p.screen, p.number,
            optional: p.optional, lights: p.lights),
    ];
    final all = <FigureRef>{...refs, ...extraRefs};
    final figures = [
      for (final (i, ref) in all.indexed)
        StoryFigure('f${i + 1}', ref, facts[ref],
            optional: !refs.contains(ref)),
    ];
    return StoryRequest._(
      brief: brief,
      language: language,
      ownLines: brief.ownLines,
      tone: dealt.tone,
      genre: dealt.genre,
      seed: dealt.idea,
      places: numbered,
      figures: figures,
      plates: {
        for (final place in numbered)
          if (place.screen.base case PlateScreenBase(:final plate))
            if (facts[plate] case final f?) plate: f,
      },
      looks: looks ?? LookChoices.none,
      effects: effects ?? EffectVocabulary.empty,
      deck: deck,
      factDeck: factDeck ?? FactDeck.empty,
      factSeed: factSeed,
    );
  }

  var request = requestOf(const [], const []);
  final characters = request.inputText.length;
  if (characters > limit) return StoryRequestTooMuch(characters, limit);
  final ownSets = {for (final s in stageSets) s.id};
  final extraSets = <StageSet>[];
  final extraRefs = <FigureRef>[];
  bool fits(StoryRequest next) => next.inputText.length <= limit;
  for (final set in optionalStageSets) {
    if (ownSets.contains(set.id) || extraSets.any((s) => s.id == set.id)) {
      continue;
    }
    final placed = [
      for (final screen in set.screens)
        for (final p in screen.figures)
          if (!refs.contains(p.figure) && !extraRefs.contains(p.figure))
            p.figure,
    ];
    final next = requestOf([...extraSets, set], [...extraRefs, ...placed]);
    if (!fits(next)) continue;
    extraSets.add(set);
    extraRefs.addAll(placed.toSet());
    request = next;
  }
  for (final ref in optionalFigures) {
    if (refs.contains(ref) ||
        extraRefs.contains(ref) ||
        !facts.containsKey(ref)) {
      continue;
    }
    final next = requestOf(extraSets, [...extraRefs, ref]);
    if (!fits(next)) continue;
    extraRefs.add(ref);
    request = next;
  }
  return StoryRequestReady(request);
}

/// What of the library's optional candidates [script] uses (plan story-types-b-c): the stage
/// sets whose optional screens its scenes play on and the optional figures it casts, places or
/// transforms into; their drawings join the story's sources.
({List<StageSetId> stageSets, List<FigureRef> figures}) usedOptional(
    StoryScript script, StoryRequest request) {
  final uses = scriptUses(script);
  final stageSets = <StageSetId>{
    for (final ref in uses.screens)
      if (request.placeOf(ref) case final place? when place.optional)
        place.stageSet.id,
  };
  return (
    stageSets: [...stageSets],
    figures: [
      for (final f in request.figures)
        if (f.optional && uses.figures.contains(f.ref)) f.ref,
    ],
  );
}

/// The figures and screens [script] uses: every cast figure, every placement's figure, every
/// figure a role turns into, and every screen a scene plays on.
({Set<FigureRef> figures, Set<ScreenRef> screens}) scriptUses(
    StoryScript script) {
  final figures = <FigureRef>{for (final c in script.cast) c.figure};
  final screens = <ScreenRef>{};
  void visit(TimelineStep step) {
    switch (step) {
      case TogetherStep(:final steps):
        steps.forEach(visit);
      case TransformStep(:final to):
        figures.add(to);
      default:
        break;
    }
  }

  for (final scene in script.scenes) {
    if (scene.backdrop case ScreenBackdrop(:final screen)) screens.add(screen);
    for (final p in scene.onStage) {
      if (p.figure case final f?) figures.add(f);
    }
    [...?scene.travel?.during, ...scene.timeline].forEach(visit);
  }
  return (figures: figures, screens: screens);
}

/// The look the chosen drawings suggest (Decision 13): `crayon` when most drawings with a
/// technique are drawn with crayons, pencils or felt pens, else `paper` (paint, collage, mixed
/// or unknown). Sent as a hint; the writer decides.
StoryStyle suggestedLook(StoryRequest request) {
  var drawn = 0, other = 0;
  for (final facts in _drawingFacts(request)) {
    for (final word in facts.drawingTechnique) {
      if (_drawnTechniques.contains(word)) {
        drawn++;
      } else {
        other++;
      }
    }
  }
  return drawn > other ? StoryStyle.crayon : StoryStyle.paper;
}

/// The time of day drawn sky bodies suggest (owner, 2026-12-31: "stars and moon are a hint that
/// the time of day is probably night"), from a picture's light words [kinds]: a drawn moon or
/// stars without a sun say `night`; a drawn sun says day, which a scene has anyway, and a
/// picture with both, or with neither, says nothing (null). It is a scene's time only when
/// the story sets none: the writer may set any time.
LookId? skyTimeHint(Iterable<String> kinds) {
  final words = {for (final k in kinds) lightSourceKindOf(k)};
  final night = words.contains('moon') || words.contains('star');
  return night && !words.contains('sun') ? LookIds.night : null;
}
