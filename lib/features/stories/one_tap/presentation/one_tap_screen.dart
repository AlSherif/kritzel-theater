// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show DictationButton, ScreenHint, dictationLanguageFor;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../stage_sets/stage_sets.dart' show StageSetLimits;
import '../../maker/maker.dart'
    show
        MakerFailed,
        MakerNotSaved,
        MakerTooMuch,
        MakerUnsuitableAnswer,
        MakerUnsuitableRequest,
        Playbill,
        PlaybillCover,
        WritingFixes,
        WritingProblemCard,
        createStoryChoicesProvider,
        makerProblemOf,
        openStoryMaker,
        openWritingAiSettings,
        resolveWritingRequest,
        storyReviewRoute,
        withLibrarySwitch,
        writingButtonHeight,
        writingColumn,
        writingHeading;
import '../../writing/writing.dart'
    show StoryMaking, maxMakerPromptLength, writeStoryProvider;
import '../domain/one_tap_session.dart';
import '../domain/one_tap_story_use_case.dart';
import 'one_tap_controller.dart';
import 'one_tap_providers.dart';

/// "One picture, one tap" (plan one-tap-story): an optional prompt (typed or said; it may name
/// the figures and their roles), the story's language, and "Take a photo" / "Choose photos"
/// (1 to [StageSetLimits.maxScreens], one screen each). Each photo is straightened at once (the
/// crop step only when its paper isn't found); then one consent and cost question for every
/// send, and the run shows one row per step and picture with "Stop". At the end the story's
/// review replaces this screen. Without a connected AI account it says so and offers the AI
/// settings (behind the parent gate).
///
/// With [making] [StoryMaking.idea] it is "One idea, one tap" (plan story-types-b-c): the idea
/// (typed or said; empty takes a story idea from the writer's list), the language and "Make
/// the story"; the device chooses figures and stage sets from the library, the writer writes
/// from them (one cost question, text only). "One picture, one tap" has the switch "The AI may
/// add more from the library" (its last state remembered on the device).
class OneTapScreen extends ConsumerStatefulWidget {
  const OneTapScreen(
      {super.key, required this.language, this.making = StoryMaking.picture});

  /// The story's language at the start (the app's).
  final String language;

  /// [StoryMaking.picture] or [StoryMaking.idea].
  final StoryMaking making;

  @override
  ConsumerState<OneTapScreen> createState() => _OneTapScreenState();
}

class _OneTapScreenState extends ConsumerState<OneTapScreen> {
  late final OneTapController _c = OneTapController(
    story: ref.read(oneTapStoryProvider),
    findFigures: ref.read(findFiguresProvider),
    language: widget.language,
    making: widget.making,
    // The default (off, owner 2026-12-25) until the device's memory is read.
    withLibrary: false,
  )..addListener(_changed);
  final _prompt = TextEditingController();

  /// The family set the switch: the remembered value read late doesn't override it.
  var _switchTouched = false;

  @override
  void initState() {
    super.initState();
    if (widget.making.hasLibrarySwitch) {
      unawaited(ref
          .read(createStoryChoicesProvider)
          .withLibrary(widget.making)
          .then((on) {
        if (mounted && !_switchTouched) _c.setWithLibrary(on);
      }));
    }
  }

  void _setWithLibrary(bool on) {
    _switchTouched = true;
    _c.setWithLibrary(on);
    unawaited(ref
        .read(createStoryChoicesProvider)
        .rememberWithLibrary(widget.making, on));
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c
      ..removeListener(_changed)
      ..dispose();
    _prompt.dispose();
    super.dispose();
  }

  /// Takes or picks the photos, straightens each (the crop step when its paper isn't found),
  /// then starts.
  Future<void> _photos({required bool camera}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final source = ref.read(photoSourceProvider);
    final List<PickedPhoto> photos;
    try {
      if (camera) {
        final photo = await source.takePhoto();
        photos = [if (photo != null) photo];
      } else {
        photos = await source.pickPhotos(limit: StageSetLimits.maxScreens);
      }
    } on Object {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      return;
    }
    if (photos.isEmpty || !mounted) return;
    _c.straightening(true);
    var unreadable = false;
    try {
      for (final (i, photo) in photos.indexed) {
        if (!mounted || !_c.canAddPicture) break;
        final drawing = await _straighten(photo, i, photos.length);
        if (drawing == null) {
          unreadable = true;
        } else if (drawing case final Drawing d) {
          _c.addPicture(d);
        }
      }
    } finally {
      for (final photo in photos) {
        unawaited(photo.discard());
      }
      _c.straightening(false);
    }
    if (!mounted) return;
    if (unreadable) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.scanUnreadable)));
    }
    if (_c.pictures.isNotEmpty) await _go();
  }

  /// One photo straightened and stored; null when unreadable, [_skipped] when the family
  /// skipped its crop step.
  Future<Object?> _straighten(PickedPhoto photo, int index, int count) async {
    final StraightenOutcome? outcome;
    try {
      final bytes = await photo.readBytes();
      outcome = await _c.straighten(bytes);
      switch (outcome) {
        case Straightened(:final drawing):
          return drawing;
        case PaperNotFound(:final detection):
          if (!mounted) return _skipped;
          _c.straightening(false);
          final corners = await askPaperCorners(context, detection,
              progress: count > 1
                  ? AppLocalizations.of(context).scanStep(index + 1, count)
                  : null);
          // Back to straightening whatever the family chose: more photos may follow.
          if (mounted) _c.straightening(true);
          if (corners == null || !mounted) return _skipped;
          return switch (await _c.straighten(bytes, corners: corners)) {
            Straightened(:final drawing) => drawing,
            _ => null,
          };
        case PhotoUnreadable() || null:
          return null;
      }
    } on Object {
      return null;
    }
  }

  static const _skipped = Object();

  /// One consent and cost question for every send, then the run; at the end the review.
  /// While the gate is asked for "Make the story" (a second tap starts nothing).
  var _starting = false;

  Future<void> _go() async {
    if (_starting) return;
    setState(() => _starting = true);
    FocusScope.of(context).unfocus();
    try {
      if (!await (_c.fromIdea
              ? ensureAiSend(context,
                  slot: AiModelSlot.story, maxCostUsd: _c.estimate)
              : ensureAiSend(context,
                  slot: AiModelSlot.vision,
                  alsoSlots: const {AiModelSlot.story},
                  maxCostUsd: _c.estimate)) ||
          !mounted) {
        return;
      }
      final run = _c.start();
      if (mounted) setState(() => _starting = false);
      _done(await run);
    } finally {
      if (mounted && _starting) setState(() => _starting = false);
    }
  }

  Future<void> _writeAgain() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      if (_c.againNeedsWriter &&
          (!await ensureAiSend(context,
                  slot: AiModelSlot.story,
                  maxCostUsd: _c.fromIdea
                      ? _c.estimate
                      : () => ref
                          .read(writeStoryProvider)
                          .maxCostUsd(_c.language)) ||
              !mounted)) {
        return;
      }
      final again = _c.writeAgain();
      if (mounted) setState(() => _starting = false);
      final end = await again;
      if (end != null) _done(end);
    } finally {
      if (mounted && _starting) setState(() => _starting = false);
    }
  }

  void _done(OneTapEnd end) {
    if (!mounted) return;
    if (end case OneTapDone(:final story)) {
      unawaited(Navigator.of(context)
          .pushReplacement(storyReviewRoute(context, story)));
    }
  }

  /// "Show where" for a request the language check blocked (plan language-check): the run
  /// stopped at writing; the idea is changed in the story maker (with this run's stage set and
  /// idea), a figure on its sheet, a stage set in its editor. Written again when every word was
  /// marked as fine.
  Future<void> _showWhere(
      OneTapWriteFailed failed, MakerUnsuitableRequest problem) async {
    final again = await resolveWritingRequest(context, ref, problem,
        WritingFixes(changeIdea: () => _toMaker(failed)));
    if (again && mounted) await _writeAgain();
  }

  /// "Show anyway" for a story the language check flagged: the parent gate, then it is kept.
  Future<void> _showAnyway() async {
    if (_starting || !await confirmShowAnyway(context) || !mounted) return;
    final end = await _c.showAnyway();
    if (end != null) _done(end);
  }

  Future<void> _toMaker(OneTapWriteFailed failed) async {
    final navigator = Navigator.of(context);
    navigator.pop();
    await openStoryMaker(navigator.context,
        stageSets: [if (failed.stageSet case final set?) set.id],
        prompt: _c.prompt,
        withLibrary: _c.withLibrary);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final connected = ref.watch(aiAccountConnectedProvider);
    final body = switch (_c.phase) {
      OneTapPhase.choosing => switch (connected) {
          AsyncData(value: false) => _noAccount(context),
          AsyncData() => _choosing(context),
          _ => const Center(child: CircularProgressIndicator()),
        },
      OneTapPhase.straightening => Center(
          key: const ValueKey('oneTapStraightening'),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l10n.oneTapStraightening),
          ]),
        ),
      OneTapPhase.running || OneTapPhase.ended => Stack(children: [
          _progress(context),
          // While the story is written, the playbill lies over the steps (plan playbill);
          // its "Stop waiting" is the run's "Stop".
          if (_c.writing)
            PlaybillCover(
                playbill: Playbill(
                    steps: _c.writeSteps,
                    brief: _c.playbill,
                    message: l10n.makerWriting),
                onStop: _c.canStop ? _c.stop : null,
                stopKey: const ValueKey('oneTapStop')),
        ]),
    };
    return PopScope(
      canPop: _c.phase != OneTapPhase.running,
      child: Scaffold(
        appBar: AppBar(
          title:
              Text(_c.fromIdea ? l10n.createFromIdea : l10n.createFromPicture),
          automaticallyImplyLeading: _c.phase != OneTapPhase.running,
          actions: [
            _c.fromIdea
                ? ScreenHint(id: 'oneTapIdea', text: l10n.hintOneTapIdea)
                : ScreenHint(id: 'oneTap', text: l10n.hintOneTap),
          ],
        ),
        body: SafeArea(child: body),
      ),
    );
  }

  Widget _noAccount(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return writingColumn(ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(l10n.oneTapNoAccount,
            key: const ValueKey('oneTapNoAccount'),
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const ValueKey('oneTapSettings'),
            style: FilledButton.styleFrom(
                minimumSize: const Size(0, writingButtonHeight)),
            onPressed: () => openWritingAiSettings(context),
            icon: const Icon(Icons.settings),
            label: Text(l10n.aiScanOpenSettings),
          ),
        ),
      ],
    ));
  }

  Widget _choosing(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void append(String text) {
      final joined = _prompt.text.trim().isEmpty
          ? text
          : '${_prompt.text.trimRight()} $text';
      final runes = joined.runes;
      _prompt.text = runes.length <= maxMakerPromptLength
          ? joined
          : String.fromCharCodes(runes.take(maxMakerPromptLength));
      _c.setPrompt(_prompt.text);
    }

    final pictures = _c.pictures;
    return writingColumn(ListView(
      key: const ValueKey('oneTapChoosing'),
      padding: const EdgeInsets.all(16),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              key: const ValueKey('oneTapPrompt'),
              controller: _prompt,
              minLines: 2,
              maxLines: 6,
              maxLength: maxMakerPromptLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText:
                    _c.fromIdea ? l10n.oneTapIdeaLabel : l10n.oneTapPromptLabel,
                hintText:
                    _c.fromIdea ? l10n.oneTapIdeaHint : l10n.oneTapPromptHint,
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              onChanged: _c.setPrompt,
            ),
          ),
          const SizedBox(width: 12),
          DictationButton(
            language: dictationLanguageFor(_c.language),
            onText: append,
          ),
        ]),
        writingHeading(context, l10n.makerLanguage),
        SegmentedButton<String>(
          key: const ValueKey('oneTapLanguage'),
          segments: [
            ButtonSegment(
                value: 'de',
                label: Text(l10n.storyLanguageGerman,
                    key: const ValueKey('oneTapLanguage-de'))),
            ButtonSegment(
                value: 'en',
                label: Text(l10n.storyLanguageEnglish,
                    key: const ValueKey('oneTapLanguage-en'))),
          ],
          selected: {_c.language},
          style: SegmentedButton.styleFrom(
              minimumSize: const Size(0, writingButtonHeight)),
          onSelectionChanged: (s) => _c.setLanguage(s.first),
        ),
        if (widget.making.hasLibrarySwitch) ...[
          const SizedBox(height: 16),
          withLibrarySwitch(context,
              key: 'oneTapWithLibrary',
              value: _c.withLibrary,
              onChanged: _setWithLibrary),
        ],
        const SizedBox(height: 24),
        if (_c.fromIdea) ...[
          // Only the text goes to the writer: the candidates' text facts, never a picture.
          AiSendNotice.estimated(
            key: const ValueKey('oneTapNotice'),
            pictures: 0,
            estimateKey: (_c.prompt, _c.language),
            estimate: () async => switch (await _c.estimate()) {
              final max? => CostEstimate(minUsd: max / 3, maxUsd: max),
              null => null,
            },
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('oneTapGo'),
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
            onPressed: _starting ? null : _go,
            icon: const Icon(Icons.auto_stories, size: 32),
            label: Text(l10n.oneTapGo),
          ),
        ] else if (pictures.isEmpty) ...[
          FilledButton.icon(
            key: const ValueKey('oneTapTakePhoto'),
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
            onPressed: () => _photos(camera: true),
            icon: const Icon(Icons.photo_camera, size: 32),
            label: Text(l10n.scanTakePhoto),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('oneTapPickPhotos'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(64)),
            onPressed: () => _photos(camera: false),
            icon: const Icon(Icons.photo_library, size: 32),
            label: Text(l10n.scanPickPhotos),
          ),
        ] else ...[
          Text(l10n.oneTapPictures(pictures.length),
              key: const ValueKey('oneTapPictures'),
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SizedBox(
            height: 96,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final p in pictures)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child:
                      SizedBox(width: 96, child: DrawingThumbnail(drawing: p)),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          // Every picture goes to the AI scan, then the story's text to the writer.
          AiSendNotice.estimated(
            key: const ValueKey('oneTapNotice'),
            pictures: pictures.length,
            estimateKey: (pictures.length, _c.prompt, _c.language),
            estimate: () async => switch (await _c.estimate()) {
              final max? => CostEstimate(minUsd: max / 3, maxUsd: max),
              null => null,
            },
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('oneTapGo'),
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
            onPressed: _starting ? null : _go,
            icon: const Icon(Icons.auto_stories, size: 32),
            label: Text(l10n.oneTapGo),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            key: const ValueKey('oneTapStartOver'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, writingButtonHeight)),
            onPressed: _c.clearPictures,
            child: Text(l10n.oneTapStartOver),
          ),
        ],
      ],
    ));
  }

  Widget _progress(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = _c.session;
    final end = _c.end;
    final rows = session?.rows ?? const <OneTapRow>[];
    return writingColumn(ListView(
      key: const ValueKey('oneTapProgress'),
      padding: const EdgeInsets.all(16),
      children: [
        for (final row in rows) _row(context, row),
        const SizedBox(height: 16),
        if (_c.canStop && !_c.writing)
          OutlinedButton.icon(
            key: const ValueKey('oneTapStop'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, writingButtonHeight)),
            onPressed: _c.stop,
            icon: const Icon(Icons.stop),
            label: Text(l10n.aiScanStop),
          ),
        ...switch (end) {
          OneTapStopped() => [
              Text(l10n.oneTapStoppedNote,
                  key: const ValueKey('oneTapStopped')),
              const SizedBox(height: 12),
              _close(context),
            ],
          OneTapFailed() => [
              Text(l10n.oneTapFailedNote, key: const ValueKey('oneTapFailed')),
              const SizedBox(height: 12),
              _close(context),
            ],
          final OneTapWriteFailed failed => [
              _writeFailedCard(failed),
              const SizedBox(height: 12),
              Wrap(spacing: 12, runSpacing: 12, children: [
                OutlinedButton.icon(
                  key: const ValueKey('oneTapToMaker'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, writingButtonHeight)),
                  onPressed: _starting ? null : () => _toMaker(failed),
                  icon: const Icon(Icons.edit_note),
                  label: Text(l10n.createFromLibrary),
                ),
                _close(context),
              ]),
            ],
          OneTapDone() || null => const [],
        },
      ],
    ));
  }

  /// The writing problem of [failed] with its ways out.
  Widget _writeFailedCard(OneTapWriteFailed failed) {
    final problem = switch (failed.failure) {
      OneTapWriteFailure.author => makerProblemOf(failed.problem!),
      OneTapWriteFailure.tooMuch => const MakerTooMuch(),
      OneTapWriteFailure.notSaved => const MakerNotSaved(),
      OneTapWriteFailure.failed => const MakerFailed(),
    };
    return WritingProblemCard(
      problem: problem,
      onRetry: _starting ? null : _writeAgain,
      retryNotSaved: failed.story != null,
      onShowWhere: problem is MakerUnsuitableRequest
          ? () => _showWhere(failed, problem)
          : null,
      onShowAnyway: problem is MakerUnsuitableAnswer && failed.toWrite != null
          ? _showAnyway
          : null,
    );
  }

  Widget _close(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(
          key: const ValueKey('oneTapClose'),
          style: FilledButton.styleFrom(
              minimumSize: const Size(0, writingButtonHeight)),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppLocalizations.of(context).scanDone),
        ),
      );

  Widget _row(BuildContext context, OneTapRow row) {
    final l10n = AppLocalizations.of(context);
    final number = (row.picture ?? 0) + 1;
    final title = switch (row.step) {
      OneTapStep.choosing => l10n.oneTapRowChoosing,
      OneTapStep.looking => l10n.oneTapRowLooking(number),
      OneTapStep.cutting => l10n.oneTapRowCutting(number),
      OneTapStep.parts => l10n.oneTapRowParts(number),
      OneTapStep.stageSet => l10n.oneTapRowStageSet,
      OneTapStep.writing => l10n.oneTapRowWriting,
    };
    final colors = Theme.of(context).colorScheme;
    final leading = switch (row.state) {
      OneTapState.waiting =>
        Icon(Icons.radio_button_unchecked, color: colors.outline),
      OneTapState.running => const SizedBox.square(
          dimension: 24, child: CircularProgressIndicator(strokeWidth: 3)),
      OneTapState.done ||
      OneTapState.alreadyThere =>
        Icon(Icons.check_circle, color: colors.primary),
      OneTapState.failedOn ||
      OneTapState.partly =>
        Icon(Icons.info_outline, color: colors.tertiary),
      OneTapState.failed => Icon(Icons.error_outline, color: colors.error),
      OneTapState.stopped => Icon(Icons.stop_circle, color: colors.outline),
    };
    final subtitle = switch (row.state) {
      OneTapState.failedOn => l10n.oneTapRowFailedOn,
      OneTapState.partly => l10n.oneTapRowPartsPartly,
      OneTapState.stopped => l10n.oneTapRowStopped,
      _ => null,
    };
    return ListTile(
      key: ValueKey('oneTapRow-${row.step.name}-${row.picture ?? 'all'}'),
      leading: SizedBox(width: 32, child: Center(child: leading)),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      minTileHeight: 56,
    );
  }
}
