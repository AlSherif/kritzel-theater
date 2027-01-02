// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import '../../playwright/playwright_model.dart'
    show
        CastPart,
        CommissionFigure,
        CommissionLine,
        DealtCards,
        PlayCommission,
        PlayLength,
        matchFacts,
        playName;
import '../../library/library_model.dart'
    show
        AnyoneSpeaks,
        FigureSpeaks,
        NarratorSpeaks,
        OneOfSpeaks,
        OtherSpeaker,
        SentText;
import '../../script/script.dart' show FigureRef, skyTimeHint;
import '../../stage_sets/stage_sets_model.dart' show StageRole;
import 'own_lines.dart';
import 'required_cast.dart';
import 'story_request.dart';

/// How each figure of [request] is called in a play, by its alias: its name (the library's,
/// else the one it has where it stands on a stage set), else what it is, else "Figure", as a play can
/// write it before a line's colon ([playName]); a
/// second of the same gets a number. Never an id. A figure without facts (gone from the
/// library) has none.
Map<String, String> speakerNames(StoryRequest request) {
  final placed = <FigureRef, String>{
    for (final place in request.places)
      for (final p in place.screen.figures)
        if (p.name case final name? when name.trim().isNotEmpty)
          p.figure: name.trim(),
  };
  final names = <String, String>{};
  final taken = <String, int>{};
  for (final figure in request.figures) {
    final facts = figure.facts;
    if (facts == null) continue;
    final base = [facts.name, placed[figure.ref], facts.what, 'Figure']
        .nonNulls
        .map(playName)
        .firstWhere((n) => n.isNotEmpty);
    final n = taken.update(base.toLowerCase(), (n) => n + 1, ifAbsent: () => 1);
    names[figure.alias] = n == 1 ? base : '$base $n';
  }
  return names;
}

/// The family's own lines of [request] as the writer is asked for them (ADR-0044): a speaker's
/// figure is called by its play name ([speakerNames]); a figure the request no longer holds,
/// or one known by name only, is looked for by its name among them and else called as it was
/// written. An unknown kind of speaker is asked as "anyone".
List<AskedLine> askedLines(StoryRequest request) {
  final names = speakerNames(request);
  final byRef = <FigureRef, String>{
    for (final figure in request.figures)
      if (names[figure.alias] case final name?) figure.ref: name,
  };
  final byName = {
    for (final MapEntry(:key, :value) in byRef.entries)
      value.toLowerCase(): key,
  };
  AskedSpeaker of(FigureSpeaks figure) {
    final written = playName(figure.name);
    final ref = byRef.containsKey(figure.ref)
        ? figure.ref
        : byName[written.toLowerCase()];
    return (name: byRef[ref] ?? written, figure: ref);
  }

  return [
    for (final line in request.ownLines)
      switch (line.speaker) {
        NarratorSpeaks() => AskedLine(line),
        final FigureSpeaks one => AskedLine(line, speakers: [of(one)]),
        OneOfSpeaks(:final figures) =>
          AskedLine(line, speakers: {for (final f in figures) of(f)}.toList()),
        AnyoneSpeaks() || OtherSpeaker() => AskedLine(line, anyone: true),
      },
  ];
}

/// What the playwright is asked for [request] (ADR-0038, decision 2): the figures by name, kind
/// and tags, the places in plain words with their lights, the family's wish and own lines, the
/// cards the request was dealt, the [audience]'s id and the [length]. No id, position or stage
/// vocabulary: the stager gets those. [more] are texts a change round carries beside the
/// request's (the story's lines, the family's changes), labelled for the word check.
///
/// With [facts], the story is dealt its checked true facts here (plan fact-cards): up to two
/// that its figures match in the story's language and that suit the [audience], those the
/// tone or the genre fits first, by the request's seed (so the same request is dealt the same
/// facts). A change round asks without them: its play is written, and a fact that comes late
/// would only be added.
PlayCommission commissionOf(StoryRequest request,
    {required String audience,
    PlayLength? length,
    Iterable<SentText> more = const [],
    bool facts = true}) {
  final names = speakerNames(request);
  final placed = [
    for (final place in request.places) ...place.screen.figures,
  ];
  final sounding = {
    for (final p in placed)
      if (p.makesSounds) p.figure,
  };
  // What each figure is (ADR-0015 as amended 2026-12-29, the reversal): a hint for the
  // playwright, who may give any of them lines. The most active role counts, of the drawing's
  // facts and of the figure's places on the stage sets.
  final placedAs = <FigureRef, Set<StageRole>>{};
  for (final p in placed) {
    placedAs.putIfAbsent(p.figure, () => {}).add(p.role);
  }
  CastPart partOf(FigureRef ref, StageRole known) {
    final roles = {known, ...?placedAs[ref]};
    return roles.contains(StageRole.actor)
        ? CastPart.character
        : roles.contains(StageRole.movable)
            ? CastPart.thing
            : CastPart.scenery;
  }

  final mustPlay = {for (final figure in requiredCast(request)) figure.alias};
  final prompt = request.brief.prompt?.trim() ?? '';
  final sets = {for (final place in request.places) place.stageSet};
  final figures = [
    for (final figure in request.figures)
      if (figure.facts case final known?)
        CommissionFigure(
          name: names[figure.alias]!,
          kind: known.what,
          summary: known.summary,
          size: known.sizeClass,
          part: partOf(figure.ref, known.role),
          makesSounds: known.makesSounds || sounding.contains(figure.ref),
          optional: figure.optional,
          mustPlay: mustPlay.contains(figure.alias),
          tags: known.tags,
        ),
  ];
  // For the match a figure's light word counts as the tag it was (`lightsource:moon`): the
  // request keeps it in a field of its own, and the fact list names subjects by that tag.
  final matched = [
    for (final figure in request.figures)
      if (figure.facts case final known?)
        CommissionFigure(
          name: names[figure.alias]!,
          kind: known.what,
          optional: figure.optional,
          tags: [
            ...known.tags,
            if (known.light case final light?) 'lightsource:$light',
          ],
        ),
  ];
  return PlayCommission(
    figures: figures,
    places: [
      for (final set in sets)
        () {
          final screens =
              request.places.where((p) => identical(p.stageSet, set)).toList();
          final lights = [for (final p in screens) ...p.lights];
          final setting = set.setting;
          return '${screens.first.optional ? 'from the family\'s library (use '
                  'it only when it fits) ' : ''}'
              '"${set.title ?? 'a drawing'}"'
              '${setting == null || setting.isEmpty ? '' : ', $setting'}'
              '${screens.length > 1 ? ' (${screens.length} places in a row, '
                  'played in order)' : ''}.'
              '${lights.isEmpty ? '' : ' Its lights: ${describeLights(lights)}.'}'
              // The lights of all its places are told together, so the hint is theirs together.
              '${skyTimeHint([
                        for (final l in lights) l.kind
                      ]) == null ? '' : ' $skyNightNote'}';
        }(),
    ],
    wish: prompt.isEmpty ? null : prompt,
    ownLines: [
      for (final line in askedLines(request))
        CommissionLine(line.text, speakers: line.names, anyone: line.anyone),
    ],
    cards: DealtCards(
        tone: request.tone,
        genre: request.genre,
        idea: request.seed,
        facts: facts
            ? matchFacts(matched,
                language: request.language,
                deck: request.factDeck,
                random: Random(request.factSeed),
                audience: audience,
                fits: [request.tone?.id, request.genre?.id].nonNulls)
            : const []),
    audience: audience,
    language: request.language,
    length: length,
    onePlaceNoWish:
        prompt.isEmpty && request.places.where((p) => !p.optional).length == 1,
    texts: [...request.sentTexts, ...more],
  );
}
