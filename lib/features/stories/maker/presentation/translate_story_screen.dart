// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../../writing/writing.dart';
import 'story_maker_controller.dart';
import 'unsuitable_places.dart';
import 'story_review_screen.dart';
import 'writing_widgets.dart';

/// "Translate into English" / "Ins Deutsche übersetzen" for a story's [language].
String translateLabel(AppLocalizations l10n, String language) =>
    translationTargetOf(language) == 'de'
        ? l10n.translateIntoGerman
        : l10n.translateIntoEnglish;

/// "Translate this story" (plan versions-and-translation): what happens, the send notice with
/// the translator's estimate, and one button; consent and the cost gate before the send
/// ([ensureAiSend]); while the AI translates, the writer's busy cover ("Stop waiting": the
/// translation still arriving is kept under Drafts); a failure as the writer's, with "Try
/// again". The new draft opens in the review in this screen's place.
class TranslateStoryScreen extends ConsumerStatefulWidget {
  const TranslateStoryScreen({super.key, required this.story});

  final Story story;

  @override
  ConsumerState<TranslateStoryScreen> createState() =>
      _TranslateStoryScreenState();
}

/// Opens the translate screen for the stored story [id] (the Stories tab's door).
Future<void> translateStoryFrom(BuildContext context, StoryId id) async {
  final library = ProviderScope.containerOf(context, listen: false)
      .read(storyLibraryProvider);
  Story? story;
  try {
    story = await library.story(id);
  } on Object {
    story = null;
  }
  if (!context.mounted) return;
  if (story == null) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
    return;
  }
  await openTranslateStory(context, story);
}

/// Opens the translate screen for [story].
Future<void> openTranslateStory(BuildContext context, Story story) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TranslateStoryScreen(story: story)));

class _TranslateStoryScreenState extends ConsumerState<TranslateStoryScreen> {
  late final TranslateStory _translate = ref.read(translateStoryProvider);
  var _busy = false;
  MakerProblem? _problem;
  Story? _notStored;

  Future<double?> _estimate() => _translate.estimate(widget.story);

  /// "Show where" for a translation the language check blocked: a story line opens in the
  /// editor at that line, the title is changed there too.
  Future<void> _showWhere(MakerUnsuitableRequest problem) async {
    final again = await resolveWritingRequest(
        context,
        ref,
        problem,
        WritingFixes(
            story: widget.story,
            renameStory: () async {
              await ref
                  .read(storyEditingProvider)
                  .edit(context, widget.story.id);
            }));
    if (again && mounted) await _start();
  }

  /// "Show anyway" for a translation the language check flagged: the parent gate, then it is
  /// stored and reviewed like any other.
  Future<void> _showAnyway(TranslatedTexts texts) async {
    if (_busy || !await confirmShowAnyway(context) || !mounted) return;
    await _start(flagged: texts);
  }

  Future<void> _start({TranslatedTexts? flagged}) async {
    if (_busy) return;
    if (_notStored == null &&
        flagged == null &&
        (!await ensureAiSend(context,
                slot: AiModelSlot.story, maxCostUsd: _estimate) ||
            !mounted)) {
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final navigator = Navigator.of(context);
    try {
      final kept = _notStored;
      final translation = kept != null
          ? await _translate.keep(kept)
          : flagged != null
              ? await _translate.keepFlagged(widget.story.id, flagged)
              : await _translate(widget.story.id);
      if (!mounted) return;
      await navigator.pushReplacement(storyReviewRoute(context, translation));
    } on TranslationNotStored catch (error) {
      _fail(const MakerNotSaved(), notStored: error.translation);
    } on TranslationProblem catch (problem) {
      _fail(switch (problem) {
        TranslationAiFailed(problem: final p, :final dailyLimitResetsAt) =>
          MakerAiFailed(AiProblem.values.byName(p.name),
              dailyLimitResetsAt: dailyLimitResetsAt),
        TranslationInvalid() => const MakerInvalid(),
        TranslationTooLong() => const MakerTooMuch(),
        TranslationUnsuitableRequest(:final findings, :final audience) =>
          MakerUnsuitableRequest(findings, audience),
        TranslationUnsuitableAnswer(
          :final words,
          :final audience,
          :final texts
        ) =>
          MakerUnsuitableAnswer(words, audience, texts: texts),
      });
    } on Object {
      _fail(const MakerFailed());
    }
  }

  void _fail(MakerProblem problem, {Story? notStored}) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
      _notStored = notStored;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final story = widget.story;
    final target = translationTargetOf(story.language);
    final language =
        target == 'de' ? l10n.storyLanguageGerman : l10n.storyLanguageEnglish;
    final title = story.title.isEmpty ? l10n.storyUnnamed : story.title;
    final problem = _problem;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.translateTitle),
        actions: [ScreenHint(id: 'translate', text: l10n.hintTranslate)],
      ),
      body: SafeArea(
        child: Stack(children: [
          ListView(
            key: const ValueKey('translateStory'),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              writingColumn(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title,
                      key: const ValueKey('translateStoryTitle'),
                      style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  Text(l10n.translateExplain(language, title),
                      key: const ValueKey('translateExplain'),
                      style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  if (_notStored == null) ...[
                    storySendNotice(
                        _estimate, (story.id.value, story.updatedAt)),
                    const SizedBox(height: 8),
                  ],
                  FilledButton.icon(
                    key: const ValueKey('translateStart'),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 64),
                        textStyle: theme.textTheme.titleLarge),
                    onPressed: _busy ? null : _start,
                    icon: const Icon(Icons.translate, size: 32),
                    label: Text(translateLabel(l10n, story.language)),
                  ),
                  if (problem != null) ...[
                    const SizedBox(height: 12),
                    WritingProblemCard(
                      problem: problem,
                      onRetry: _start,
                      retryNotSaved: true,
                      onShowWhere: problem is MakerUnsuitableRequest
                          ? () => _showWhere(problem)
                          : null,
                      onShowAnyway: switch (problem) {
                        MakerUnsuitableAnswer(:final texts?) => () =>
                            _showAnyway(texts),
                        _ => null,
                      },
                      message: switch (problem) {
                        MakerInvalid() => l10n.translateInvalid,
                        MakerTooMuch() => l10n.translateTooLong,
                        _ => null,
                      },
                    ),
                  ],
                ],
              )),
            ],
          ),
          if (_busy)
            WritingBusy(
                message: l10n.translating,
                onStop: () => Navigator.of(context).maybePop()),
        ]),
      ),
    );
  }
}
