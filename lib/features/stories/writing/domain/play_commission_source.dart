// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../playwright/playwright_model.dart'
    show CommissionFigure, DealtCards, PlayCommission, PlayLength;
import 'sent_texts.dart';
import 'story_request.dart';

/// How each figure of [request] is called in a play, by its alias: its name, else what it is;
/// a second of the same gets a number. A figure without facts (gone from the library) has none.
Map<String, String> speakerNames(StoryRequest request) {
  final names = <String, String>{};
  final taken = <String, int>{};
  for (final figure in request.figures) {
    final facts = figure.facts;
    if (facts == null) continue;
    final base = switch (facts.name?.trim()) {
      final name? when name.isNotEmpty => name,
      _ => (facts.what ?? figure.alias).trim(),
    };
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
PlayCommission commissionOf(StoryRequest request,
    {required String audience,
    PlayLength? length,
    Iterable<SentText> more = const []}) {
  final names = speakerNames(request);
  final sets = {for (final place in request.places) place.stageSet};
  final prompt = request.brief.prompt?.trim() ?? '';
  return PlayCommission(
    figures: [
      for (final figure in request.figures)
        if (figure.facts case final facts?)
          CommissionFigure(
            name: names[figure.alias]!,
            kind: facts.what,
            summary: facts.summary,
            size: facts.sizeClass,
            makesSounds: facts.makesSounds,
            optional: figure.optional,
            tags: facts.tags,
          ),
    ],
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
        tone: request.tone, genre: request.genre, idea: request.seed),
    audience: audience,
    language: request.language,
    length: length,
    onePlaceNoWish:
        prompt.isEmpty && request.places.where((p) => !p.optional).length == 1,
    texts: [...request.sentTexts, ...more],
  );
}
