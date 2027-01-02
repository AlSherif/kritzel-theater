// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/ai_access/ai_access.dart';

import '../../script/script.dart';

// The translator's LLM format (plan versions-and-translation, Decision 5): text only, one
// request per story; the answer is the title and a text per id. Instructions in English, like
// every model instruction (the gateway puts the kid-safe preamble before them).

/// The version of this format; stored nowhere, raised when the schema or a field's meaning
/// changes (the eval's records name it).
const translationLlmFormatVersion = 1;

/// The schema's name for the provider.
const translationSchemaName = 'translation';

/// The answer: the title and one entry per text id.
final translationSchema = PortableSchema.object({
  'title': PortableSchema.text,
  'texts': PortableSchema.list(PortableSchema.object({
    'id': PortableSchema.text,
    'text': PortableSchema.text,
  })),
});

/// The longest text stored per answer field (the gateway refuses longer ones, never cuts):
/// a line's limit for every text, the title's for the title; a name or stage wish over its
/// own stored limit goes to the repair round ([translationProblems]).
const translationFieldLimits = <String, int>{
  'title': ScriptLimits.maxNameLength,
  'text': ScriptLimits.maxLineLength,
  'id': 40,
};

/// The answer's token cap: a whole story's texts (about 2,000 characters at most) with the
/// model's reasoning.
const translationMaxOutputTokens = 8000;

/// The language names the instructions use.
String languageName(String tag) => switch (tag) {
      'de' => 'German',
      'en' => 'English',
      _ => tag,
    };

/// The asked limits of a text by its kind and of the title, in characters: the same as the
/// writer's (`writing`'s `askedLimits`; a test holds them together), stated here because they
/// are part of this format.
const _askedName = 30,
    _askedLine = 160,
    _askedStageWish = 160,
    _askedTitle = 40;

/// The longest text the translator is asked for: the asked limit for its kind, or half as long
/// again as the original when that is longer, never over the stored limit (the owner's rule:
/// ask for less than is stored).
int askedLimitOf(ScriptTextKind kind, String original) {
  final asked = switch (kind) {
    ScriptTextKind.name => _askedName,
    ScriptTextKind.line => _askedLine,
    ScriptTextKind.stageWish => _askedStageWish,
  };
  final longer = (original.runes.length * 3 / 2).ceil();
  final limit = asked > longer ? asked : longer;
  return limit < kind.maxLength ? limit : kind.maxLength;
}

/// The title's asked limit, as [askedLimitOf].
int askedTitleLimitOf(String title) {
  final longer = (title.runes.length * 3 / 2).ceil();
  final limit = _askedTitle > longer ? _askedTitle : longer;
  return limit < ScriptLimits.maxNameLength
      ? limit
      : ScriptLimits.maxNameLength;
}

/// The task of the first request.
const translateTask = 'Translate every text listed below and the title. Answer '
    'with the title and, in "texts", one entry per id of the list, each id '
    'exactly once, with its translated text.';

/// The task of the repair round.
const repairTranslationTask = 'Your translation below has the problems listed '
    'after it. Fix exactly those and keep the rest; answer again with the '
    'title and every text, one entry per id.';

/// The translator's instructions from [from] into [to], with [task].
String translationInstructions(
        {required String from, required String to, required String task}) =>
    '''
You translate a short puppet-theater story for a family from ${languageName(from)} into ${languageName(to)}. The family hears the lines spoken and reads them as captions.

$task

- Translate the meaning, in simple, warm words a young child understands; keep the tone (funny, calm, a little spooky) and every line's speaker and order. Do not add, drop or merge lines, and do not explain anything.
- Role names (kind "name") are shown in captions: give each role a name in ${languageName(to)}. A name that is a word or a description ("Igel", "der kleine Drache", "Mr. Fox") becomes the matching ${languageName(to)} word or phrase ("Hedgehog", "the little dragon", "Herr Fuchs"); a given name (Anna, Max) stays as it is. Use the same translated name wherever the lines mention that role.
- Lines (kind "line") are narration or a role's words; a stage wish (kind "stageWish") is a short note on what the stage should show.
- Each text at most its "max" characters, the title at most its "max".''';

/// The first request's input text: the languages, the title and every text with its id, kind
/// and asked limit, as JSON.
String translationInputOf(List<ScriptText> texts, String title,
        {required String from, required String to}) =>
    jsonEncode({
      'from': from,
      'to': to,
      'title': {'text': title, 'max': askedTitleLimitOf(title)},
      'texts': [
        for (final t in texts)
          {
            'id': t.id,
            'kind': t.kind.name,
            'text': t.text,
            'max': askedLimitOf(t.kind, t.text),
          },
      ],
    });

/// A request of the translator: text only, the story slot, its schema and stored limits.
/// With [check] and [repair] the gateway sends at most one repair (plan provider-port, D3).
AiRequest translationAiRequest(String instructions, String text,
        {AnswerCheck? check,
        RepairRequest? repair,
        List<AiTextPart> outgoing = const []}) =>
    AiRequest(
      slot: AiModelSlot.story,
      instructions: instructions,
      parts: [AiText(text)],
      schemaName: translationSchemaName,
      jsonSchema: translationSchema,
      maxOutputTokens: translationMaxOutputTokens,
      fieldLimits: translationFieldLimits,
      check: check,
      repair: repair,
      outgoingText: outgoing,
    );

/// An answer read: its [title] (null when missing or blank) and the [texts] by id (the first
/// entry of an id; blank texts left out, so they count as missing).
typedef TranslationAnswer = ({String? title, Map<String, String> texts});

/// Reads [answer] as written; what doesn't fit the shape is left out here (the whole answer is
/// kept by the caller and goes into the repair round).
TranslationAnswer readTranslation(Map<String, Object?> answer) {
  final title = switch (answer['title']) {
    final String t when t.trim().isNotEmpty => t.trim(),
    _ => null,
  };
  final texts = <String, String>{};
  if (answer['texts'] case final List<Object?> list) {
    for (final entry in list) {
      if (entry case {'id': final String id, 'text': final String text}
          when text.trim().isNotEmpty) {
        texts.putIfAbsent(id.trim(), () => text.trim());
      }
    }
  }
  return (title: title, texts: texts);
}

/// The problems of [read] against the [texts] asked for, as the repair round lists them:
/// a missing title (unless the story has none: [withTitle] false), a missing id, a text over
/// its stored limit. Empty when the answer is complete; an id that wasn't asked for is ignored.
List<String> translationProblems(TranslationAnswer read, List<ScriptText> texts,
    {bool withTitle = true}) {
  return [
    if (withTitle && read.title == null) 'the title is missing',
    if (read.title case final title?
        when title.runes.length > ScriptLimits.maxNameLength)
      'the title is too long (at most ${askedTitleLimitOf(title)} characters)',
    for (final t in texts)
      if (!read.texts.containsKey(t.id))
        'the text "${t.id}" is missing or empty'
      else if (read.texts[t.id]!.runes.length > t.maxLength)
        'the text "${t.id}" is too long (at most '
            '${askedLimitOf(t.kind, t.text)} characters)',
  ];
}

/// The repair round's input: the first input, the answer and its [problems].
String repairTranslationInputOf(List<ScriptText> texts, String title,
        Map<String, Object?> answer, List<String> problems,
        {required String from, required String to}) =>
    '${translationInputOf(texts, title, from: from, to: to)}\n\n'
    'Your translation:\n${jsonEncode(answer)}\n\n'
    'Problems:\n${problems.map((p) => '- $p').join('\n')}\n';
