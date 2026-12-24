// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../library/library.dart'
    show
        ScriptedStory,
        Story,
        StoryBrief,
        StoryId,
        StoryLibrary,
        newStoryId,
        translationTargetOf;
import '../../script/script.dart';
import 'story_session.dart' show newVersionOf, withAudience;
import 'story_translator.dart';

/// "Translate this story" (plan versions-and-translation, Decisions 2–4): the story's texts
/// ([storyTexts]: the title, every narration and line, the cast's names and stage wishes) go to
/// the [StoryTranslator]; the result becomes a new story based on the original
/// ([newVersionOf]: a new id, `basedOn` the original, the `draft` mark, no `sample` mark, the
/// original's other marks and what this version doesn't know kept, the brief and the sources
/// copied) in the other language, for the audience whose rules the translation was written under
/// (plan audience-setting, Decision 5), with every recording removed (its lines are spoken by the
/// new language's voices; the original keeps them). The original is never changed.
final class TranslateStory {
  TranslateStory({
    required StoryLibrary library,
    required StoryTranslator translator,
    StoryId Function()? newId,
    DateTime Function()? now,
  })  : _library = library,
        _translator = translator,
        _newId = newId ?? (() => StoryId(newStoryId())),
        _now = now ?? DateTime.now;

  final StoryLibrary _library;
  final StoryTranslator _translator;
  final StoryId Function() _newId;
  final DateTime Function() _now;

  /// What translating [story] may cost at most in USD (every send); null when unknown.
  Future<double?> estimate(Story story) =>
      _translator.estimateCostUsd(storyTexts(_scriptOf(story)), story.title,
          from: story.language, to: translationTargetOf(story.language));

  /// Translates the stored story [id] into the other language and stores the translation;
  /// returns it as stored. Throws a [TranslationProblem] when the translator fails,
  /// [TranslationNotStored] (with the translation, paid for) when the store refused it, and a
  /// [StateError] when the story is gone.
  Future<Story> call(StoryId id) async {
    final original = await _library.story(id);
    if (original == null) throw StateError('no story $id');
    final script = _scriptOf(original);
    final to = translationTargetOf(original.language);
    final texts = storyTexts(script);
    final translated = await _translator.translate(texts, original.title,
        from: original.language, to: to);
    final StoryScript changed;
    switch (withTexts(script, translated.texts)) {
      case Edited(script: final s) || Unchanged(script: final s):
        changed = s;
      case EditRefused(:final reason):
        throw TranslationInvalid([
          reason == EditRefusal.breaksRule
              ? 'the translated story breaks a rule of the stage '
                  '(e.g. too long to play)'
              : 'the translated texts don\'t fit (${reason.name})'
        ], costUsd: translated.costUsd, sends: translated.sends);
    }
    final title = translated.title.trim();
    final translation = withAudience(
        newVersionOf(original, id: _newId(), now: _now()).copyWith(
          title: title.isEmpty ? original.title : title,
          language: to,
          brief: () => _briefOf(original.brief),
          content: original.content.withScript(withoutRecordings(changed)),
        ),
        translated.audience,
        extraRules: translated.extraRules);
    return keep(translation);
  }

  /// Stores [translation] (again, after [TranslationNotStored]): no new request.
  Future<Story> keep(Story translation) async {
    try {
      return await _library.save(translation);
    } on Object catch (error) {
      throw TranslationNotStored(translation, error);
    }
  }

  /// The translation's brief: the original's without its own lines, which are in the original's
  /// language and kept word for word by a change round (the translated script holds them,
  /// translated); the wish stays (the writer reads any language).
  static StoryBrief? _briefOf(StoryBrief? brief) => brief == null
      ? null
      : StoryBrief(
          prompt: brief.prompt,
          tone: brief.tone,
          genre: brief.genre,
          seed: brief.seed,
          stageSets: brief.stageSets,
          figures: brief.figures,
          extras: brief.extras,
        );

  static StoryScript _scriptOf(Story story) => switch (story.content) {
        ScriptedStory(:final script) => script,
      };
}

/// [script] with no recorded line: each line is spoken by the voice again (Decision 3).
StoryScript withoutRecordings(StoryScript script) {
  var current = script;
  for (final scene in script.scenes) {
    for (final (:path, :line) in linesWithPaths(scene)) {
      if (line.recording == null) continue;
      if (removeRecording(current, path) case Edited(script: final s)) {
        current = s;
      }
    }
  }
  return current;
}

/// The store refused the [translation] (e.g. the disk is full); [keep] it again without a new
/// request.
final class TranslationNotStored implements Exception {
  const TranslationNotStored(this.translation, this.cause);

  final Story translation;
  final Object cause;

  @override
  String toString() => 'TranslationNotStored($cause)';
}
