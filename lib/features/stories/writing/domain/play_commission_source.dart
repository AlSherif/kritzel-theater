// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import '../../playwright/playwright_model.dart'
    show
        CommissionFigure,
        DealtCards,
        PlayCommission,
        PlayLength,
        matchFacts,
        playName;
import '../../script/script.dart' show FigureRef;
import '../../stage_sets/stage_sets.dart' show StageRole;
import 'sent_texts.dart';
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
  // Who may be given lines (ADR-0015 as amended 2026-12-29): every character (an actor by
  // the drawing's facts or by its role on a stage set), and a thing the family gave a voice:
  // the speaker of an own line, or named in the wish.
  final actors = {
    for (final p in placed)
      if (p.role == StageRole.actor) p.figure,
  };
  final lineSpeakers = {
    for (final line in request.ownLines)
      if (line.speaker case final speaker?) speaker.toLowerCase(),
  };
  final prompt = request.brief.prompt?.trim() ?? '';
  final wish = prompt.toLowerCase();
  bool voiced(String name) =>
      lineSpeakers.contains(name.toLowerCase()) ||
      RegExp(
              '(?<![\\p{L}\\p{N}])${RegExp.escape(name.toLowerCase())}'
              '(?![\\p{L}\\p{N}])',
              unicode: true)
          .hasMatch(wish);
  final sets = {for (final place in request.places) place.stageSet};
  final figures = [
    for (final figure in request.figures)
      if (figure.facts case final known?)
        CommissionFigure(
          name: names[figure.alias]!,
          kind: known.what,
          summary: known.summary,
          size: known.sizeClass,
          speaks: known.role == StageRole.actor ||
              actors.contains(figure.ref) ||
              voiced(names[figure.alias]!),
          makesSounds: known.makesSounds || sounding.contains(figure.ref),
          optional: figure.optional,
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
              '${lights.isEmpty ? '' : ' Its lights: ${describeLights(lights)}.'}';
        }(),
    ],
    wish: prompt.isEmpty ? null : prompt,
    ownLines: [
      for (final line in request.ownLines)
        (speaker: line.speaker, text: line.text),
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
