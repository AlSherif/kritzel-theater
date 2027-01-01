// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show DictationButton, ScreenHint, dictationLanguageFor;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceKind, ResourceRef;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart' show Story;
import '../../script/script.dart' show ScriptLimits;
import '../../stage_sets/stage_sets.dart'
    show StageSetLimits, storiesItemLinksProvider, storiesMadeTogetherProvider;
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
        everyonePlaysSwitch,
        makerProblemOf,
        openStoryMaker,
        openWritingAiSettings,
        resolveWritingRequest,
        storyReviewRoute,
        withLibrarySwitch,
        writingButtonHeight,
        wishNote,
        writingColumn,
        writingHeading;
import '../../writing/writing.dart'
    show StoryMaking, maxMakerPromptLength, writeStoryProvider;
import '../domain/one_tap_session.dart';
import '../domain/one_tap_story_use_case.dart';
import 'made_together_screen.dart';
import 'one_tap_controller.dart';
import 'one_tap_providers.dart';

/// "One picture, one tap" (plan one-tap-story): an optional prompt (typed or said; it may name
/// the figures and their roles), the story's language, and "Take a photo" / "Choose photos"
/// (1 to [StageSetLimits.maxScreens], one screen each). Each photo is straightened at once (the
/// crop step only when its paper isn't found); then one consent and cost question for every
/// send, and the run shows one row per step and picture with "Stop". Without a connected AI account it says so and offers the AI
/// settings (behind the parent gate).
///
/// With [making] [StoryMaking.idea] it is "One idea, one tap" (plan story-types-b-c): the idea
/// (typed or said; empty takes a story idea from the writer's list), the language and "Make
/// the story"; the device chooses figures and stage sets from the library, the writer writes
/// from them (one cost question, text only). "One picture, one tap" has the switch "The AI may
/// add more from the library" (its last state remembered on the device).
///
/// With [from] (plan one-tap-from-anywhere) it starts from saved pictures or a stage set: it
/// shows them as tiles and the figures that would play as a row (a tap leaves one out, struck
/// through), and the run does only what is missing; "One picture, one tap" reaches the same
/// form through "From my pictures". "Everyone plays" (ADR-0035) is a switch of every story
/// from pictures or a stage set, remembered on the device; with more figures than a story can
/// cast the screen names who plays before sending. Every step is a [StepRow]; a row that is
/// done or was there already opens what it made while the run goes on, and the rows stay
/// after the run, after "Stop" and after a failure.
///
/// The run's end is "Made together" (plan made-together): the page of the run's first picture
/// (for a run on a stage set or from an idea: of the story it wrote) takes this screen's
/// place after done, "Stop" and a failed stage set; the review is one tap away there. A
/// writing problem keeps this screen, whose card has the ways out, with "Made together"
/// beside them.
class OneTapScreen extends ConsumerStatefulWidget {
  const OneTapScreen(
      {super.key,
      required this.language,
      this.making = StoryMaking.picture,
      this.from,
      this.returnsToChain = false});

  /// Opened from "Made together" of what the run starts from: the run's end closes this
  /// screen and shows that page again, instead of opening a second one.
  final bool returnsToChain;

  /// Saved pictures or a stage set to start from; null: new photos (or an idea).
  final OneTapStart? from;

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
    from: widget.making == StoryMaking.picture ? widget.from : null,
  )..addListener(_changed);
  final _prompt = TextEditingController();

  /// The family set the switch: the remembered value read late doesn't override it.
  var _switchTouched = false;
  var _everyoneTouched = false;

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
    if (!_c.fromIdea) {
      unawaited(ref
          .read(createStoryChoicesProvider)
          .everyonePlays(widget.making)
          .then((on) {
        if (mounted && !_everyoneTouched) _c.setEveryonePlays(on);
      }));
    }
  }

  void _setEveryonePlays(bool on) {
    _everyoneTouched = true;
    _c.setEveryonePlays(on);
    unawaited(ref
        .read(createStoryChoicesProvider)
        .rememberEveryonePlays(widget.making, on));
  }

  /// "From my pictures": the library's Pictures tab picks them; the run then starts from
  /// those and skips what each has.
  Future<void> _fromMyPictures() async {
    final pick = ref.read(pickForOneTapProvider);
    if (pick == null) return;
    final pictures = await pick.pictures(context);
    if (pictures == null || pictures.isEmpty || !mounted) return;
    await _c.usePictures(pictures);
  }

  /// Opens the page of [item] over this screen (a run goes on below) and reads what the run
  /// starts from again afterwards.
  Future<void> _open(ResourceRef item) async {
    final open = ref.read(storiesItemLinksProvider).open;
    if (open == null) return;
    await open(context, item);
    if (mounted) await _c.reload();
  }

  void _setWithLibrary(bool on) {
    _switchTouched = true;
    _c.setWithLibrary(on);
    unawaited(ref
        .read(createStoryChoicesProvider)
        .rememberWithLibrary(widget.making, on));
  }

  void _changed() {
    if (!mounted) return;
    _reportRun();
    setState(() {});
    _followRunning();
  }

  late final OneTapRuns _runs = ref.read(oneTapRunsProvider.notifier);

  /// This screen's run among [_runs].
  final _run = Object();
  var _reported = false;

  /// Tells the app that a run goes on here and on which pictures ([oneTapRunningProvider],
  /// [oneTapPicturesProvider]), and when it is over.
  void _reportRun() {
    final busy = _c.phase == OneTapPhase.running ||
        _c.phase == OneTapPhase.straightening;
    if (busy) {
      _runs.goesOn(_run, _c.workingOn);
    } else if (_reported) {
      _runs.ended(_run);
    }
    _reported = busy;
  }

  @override
  void dispose() {
    if (_reported) {
      // After the frame's build: providers don't change while the tree is torn down.
      final (runs, run) = (_runs, _run);
      scheduleMicrotask(() => runs.ended(run));
    }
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
      if (mounted) showNote(context, l10n.actionFailed);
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
      showNote(context, l10n.scanUnreadable);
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
      // Only the text goes out when no picture needs a look or its figures' parts.
      if (!await (_c.fromIdea || _c.picturesSent == 0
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
                      : () => ref.read(writeStoryProvider).maxCostUsd(
                          _c.language,
                          everyonePlays: _c.everyonePlays)) ||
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

  /// The run's end (plan made-together): "Made together" takes this screen's place, for the
  /// run's first picture, else for the story it wrote; the review is one tap away there (the
  /// story's row). Not after a writing problem: its card has the ways out, which only this
  /// screen offers. When the family is on a page a row opened, nothing moves under it: back
  /// here the rows show what was made and the ways on.
  void _done(OneTapEnd end) {
    if (!mounted || end is OneTapWriteFailed) return;
    if (ModalRoute.of(context)?.isCurrent ?? true) _toChain(end);
  }

  /// The picture or story whose chain shows what the run [end]ed with: its first picture;
  /// for a run on a stage set or from an idea the story it wrote; null when there is neither.
  ResourceRef? _chainSubject(OneTapEnd? end) {
    if (_c.startPictures.firstOrNull case final first?) {
      return ResourceRef(ResourceKind.drawing, first.id.value);
    }
    if (end case OneTapDone(:final story)) {
      return ResourceRef(ResourceKind.story, story.id.value);
    }
    return null;
  }

  /// Leaves for "Made together" of what the run made; a stopped or failed run says so on
  /// the way (the page itself knows nothing of a run). Nothing happens when the run has
  /// neither a picture nor a story: the rows and "Done" stay. Not [say]: the screen said it.
  void _toChain(OneTapEnd? end, {bool say = true}) {
    final subject = _chainSubject(end);
    if (subject == null) return;
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final door = ref.read(storiesMadeTogetherProvider);
    final note = switch (end) {
      OneTapStopped() when say => l10n.oneTapStoppedNote,
      OneTapFailed() when say => l10n.oneTapFailedNote,
      _ => null,
    };
    // Said before this screen goes: the note lies in the app's top overlay and stays.
    if (note != null) {
      showNote(context, note, key: const ValueKey('oneTapEndNote'));
    }
    if (widget.returnsToChain) {
      navigator.pop();
    } else if (door != null) {
      // Through the app's door, from the screen below: a "Made together" page of this
      // subject that is already open there is returned to, not opened a second time.
      navigator.pop();
      unawaited(door(navigator.context, subject));
    } else {
      unawaited(navigator.pushReplacement(madeTogetherRoute(subject)));
    }
  }

  void _openReview(Story story) => unawaited(
      Navigator.of(context).pushReplacement(storyReviewRoute(context, story)));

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
          AsyncData() when _c.gone => _goneNote(context),
          AsyncData() when !_c.loading => _choosing(context),
          _ => const Center(child: WaitingMark()),
        },
      OneTapPhase.straightening => Center(
          key: const ValueKey('oneTapStraightening'),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const WaitingMark(icon: KIcons.scanCrop, size: 56),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: WrittenText(l10n.oneTapStraightening,
                  size: WrittenSize.title,
                  maxLines: 3,
                  align: WritingAlign.centre),
            ),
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
      child: PaperScreen(
        title: _c.fromIdea ? l10n.createFromIdea : l10n.createFromPicture,
        screenId: _c.fromIdea ? 'oneTapIdea' : 'oneTap',
        // No way back while the run goes on: "Stop" ends it.
        leading:
            _c.phase == OneTapPhase.running ? const SizedBox(width: 8) : null,
        actions: [
          _c.fromIdea
              ? ScreenHint(id: 'oneTapIdea', text: l10n.hintOneTapIdea)
              : _c.from != null
                  ? ScreenHint(id: 'oneTapFrom', text: l10n.hintOneTapFrom)
                  : ScreenHint(id: 'oneTap', text: l10n.hintOneTap),
        ],
        body: body,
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
          child: KritzelButton(
            key: const ValueKey('oneTapSettings'),
            onPressed: () => openWritingAiSettings(context),
            icon: KIcons.settings,
            label: l10n.aiScanOpenSettings,
          ),
        ),
      ],
    ));
  }

  /// What the screen should start from was deleted meanwhile.
  Widget _goneNote(BuildContext context) => writingColumn(ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(AppLocalizations.of(context).oneTapNothingToStart,
              key: const ValueKey('oneTapGone'),
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          _close(context),
        ],
      ));

  /// One figure of the row "Who plays": a tap leaves it out (struck through), another takes
  /// it back. With more players than a story can cast, those beyond the cast are fainter.
  Widget _player(BuildContext context, Figure figure) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final out = _c.leftOut.contains(figure.id);
    final cast = _c.castWhenTooMany;
    final beyond =
        cast.isNotEmpty && !out && !cast.any((f) => f.id == figure.id);
    final name = figure.name ?? l10n.whatNextFigureUnnamed;
    final k = math.min(componentScaleOf(context), 1.4);
    return Pressable(
      key: ValueKey('oneTapPlayer-${figure.id.value}'),
      label:
          out ? l10n.oneTapPlayerLeftOut(name) : l10n.oneTapPlayerPlays(name),
      onPressed: () => _c.toggleLeftOut(figure.id),
      child: SizedBox(
        width: 96 * k,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(alignment: Alignment.center, children: [
              Opacity(
                opacity: out
                    ? 0.3
                    : beyond
                        ? 0.6
                        : 1,
                child: SizedBox.square(
                    dimension: 64 * k, child: FigureSprite(figure: figure.id)),
              ),
              // Left out: struck through by a drawn line.
              if (out)
                Positioned(
                  left: 0,
                  right: 0,
                  child: Transform.rotate(
                    angle: -0.42,
                    child: DrawnLine(
                        key: ValueKey('oneTapPlayerStruck-${figure.id.value}'),
                        colour: KritzelThemeScope.of(context).preset.ink,
                        seed: figure.id.value.hashCode & 0xff,
                        height: 12,
                        weight: 1.6),
                  ),
                ),
            ]),
            const SizedBox(height: 4),
            Text(name,
                key: ValueKey('oneTapPlayerName-${figure.id.value}'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                    decoration: out ? TextDecoration.lineThrough : null,
                    color: out ? theme.disabledColor : null)),
          ]),
        ),
      ),
    );
  }

  /// What a run from saved pictures or a stage set starts from: the tiles, who plays, what is
  /// sent, and "Make the story".
  List<Widget> _fromSaved(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final links = ref.watch(storiesItemLinksProvider);
    final pictures = _c.startPictures;
    final players = _c.players;
    final cast = _c.castWhenTooMany;
    final k = math.min(componentScaleOf(context), 1.4);
    Widget tile(String key, ResourceRef item, Widget picture, String label) =>
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: SizedBox(
            width: 112 * k,
            child: DrawnTile(
              key: ValueKey(key),
              label: label,
              picture: picture,
              onTap: links.open == null ? null : () => _open(item),
            ),
          ),
        );
    return [
      if (_c.stageSet case final set?) ...[
        writingHeading(context, l10n.oneTapStartsOnStageSet,
            key: const ValueKey('oneTapStageSetHeading')),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(
            height: 132 * k,
            child: tile(
                'oneTapStageSet',
                ResourceRef(ResourceKind.stageSet, set.id.value),
                links.preview?.call(
                        ResourceRef(ResourceKind.stageSet, set.id.value),
                        size: 96) ??
                    const Center(child: DrawnIcon(KIcons.stageSets, size: 48)),
                set.title ?? l10n.stageSetUnnamed),
          ),
        ),
      ] else ...[
        writingHeading(context, l10n.oneTapPictures(pictures.length),
            key: const ValueKey('oneTapPictures')),
        SizedBox(
          height: 132 * k,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final (i, p) in pictures.indexed)
              tile(
                  'oneTapPicture-${p.id.value}',
                  ResourceRef(ResourceKind.drawing, p.id.value),
                  DrawingThumbnail(drawing: p),
                  l10n.scanStep(i + 1, pictures.length)),
          ]),
        ),
      ],
      if (players.isNotEmpty) ...[
        writingHeading(context, l10n.oneTapPlayers),
        Text(l10n.oneTapPlayersLine, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 8),
        Wrap(
            key: const ValueKey('oneTapPlayers'),
            spacing: 4,
            runSpacing: 4,
            children: [for (final f in players) _player(context, f)]),
      ],
      const SizedBox(height: 8),
      everyonePlaysSwitch(context,
          key: 'oneTapEveryonePlays',
          value: _c.everyonePlays,
          onChanged: _setEveryonePlays),
      if (cast.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
              l10n.oneTapAboveLimit(
                  ScriptLimits.maxCharacters,
                  [for (final f in cast) f.name ?? l10n.whatNextFigureUnnamed]
                      .join(', ')),
              key: const ValueKey('oneTapAboveLimit'),
              style: theme.textTheme.bodyLarge),
        ),
      if (widget.making.hasLibrarySwitch)
        withLibrarySwitch(context,
            key: 'oneTapWithLibrary',
            value: _c.withLibrary,
            onChanged: _setWithLibrary),
      const SizedBox(height: 16),
      // Only what is missing is sent: a picture's look or its figures' parts, then the text.
      AiSendNotice.estimated(
        key: const ValueKey('oneTapNotice'),
        pictures: _c.picturesSent,
        estimateKey: (
          [for (final p in pictures) p.id.value].join(','),
          _c.stageSet?.id.value,
          _c.prompt,
          _c.language,
          _c.everyonePlays,
        ),
        estimate: () async => switch (await _c.estimate()) {
          final max? => CostEstimate(minUsd: max / 3, maxUsd: max),
          null => null,
        },
      ),
      const SizedBox(height: 12),
      KritzelButton(
        key: const ValueKey('oneTapGo'),
        onPressed: _starting || !_c.canStart ? null : _go,
        icon: KIcons.storyCreate,
        label: l10n.oneTapGo,
      ),
      // Reached through "From my pictures": back to the photos.
      if (widget.from == null) ...[
        const SizedBox(height: 12),
        KritzelButton(
          key: const ValueKey('oneTapStartOver'),
          rank: ActionRank.secondary,
          icon: KIcons.startOver,
          onPressed: _c.clearPictures,
          label: l10n.oneTapStartOver,
        ),
      ],
    ];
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
    final fromSaved = _c.from != null;
    final canPick = ref.watch(pickForOneTapProvider) != null;
    return writingColumn(ListView(
      key: const ValueKey('oneTapChoosing'),
      padding: const EdgeInsets.all(16),
      children: [
        wishNote(context, children: [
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
        if (fromSaved) ...[
          const SizedBox(height: 24),
          ..._fromSaved(context),
        ] else ...[
          if (widget.making.hasLibrarySwitch) ...[
            const SizedBox(height: 16),
            withLibrarySwitch(context,
                key: 'oneTapWithLibrary',
                value: _c.withLibrary,
                onChanged: _setWithLibrary),
          ],
          // Every story from pictures: the figures the scan finds must all play.
          if (!_c.fromIdea)
            everyonePlaysSwitch(context,
                key: 'oneTapEveryonePlays',
                value: _c.everyonePlays,
                onChanged: _setEveryonePlays),
          const SizedBox(height: 24),
        ],
        if (fromSaved)
          // Everything is above: the tiles, who plays, the notice and "Make the story".
          const SizedBox.shrink()
        else if (_c.fromIdea) ...[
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
          KritzelButton(
            key: const ValueKey('oneTapGo'),
            onPressed: _starting ? null : _go,
            icon: KIcons.storyCreate,
            label: l10n.oneTapGo,
          ),
        ] else if (pictures.isEmpty) ...[
          // What the story starts from, as tiles: a new photo, photos from the device,
          // pictures the library holds.
          _startTiles(context, canPick: canPick),
        ] else ...[
          writingHeading(context, l10n.oneTapPictures(pictures.length),
              key: const ValueKey('oneTapPictures')),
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
            estimateKey: (
              pictures.length,
              _c.prompt,
              _c.language,
              _c.everyonePlays
            ),
            estimate: () async => switch (await _c.estimate()) {
              final max? => CostEstimate(minUsd: max / 3, maxUsd: max),
              null => null,
            },
          ),
          const SizedBox(height: 12),
          KritzelButton(
            key: const ValueKey('oneTapGo'),
            onPressed: _starting ? null : _go,
            icon: KIcons.storyCreate,
            label: l10n.oneTapGo,
          ),
          const SizedBox(height: 12),
          KritzelButton(
            key: const ValueKey('oneTapStartOver'),
            rank: ActionRank.secondary,
            icon: KIcons.startOver,
            onPressed: _c.clearPictures,
            label: l10n.oneTapStartOver,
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
    // Every row is built (a run has at most twenty): the running one is brought into view,
    // also on a phone at a large text size, where the list is longer than the screen.
    return writingColumn(SingleChildScrollView(
      key: const ValueKey('oneTapProgress'),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final row in rows) _row(context, row),
        const SizedBox(height: 16),
        if (_c.canStop && !_c.writing)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: KritzelButton(
              key: const ValueKey('oneTapStop'),
              rank: ActionRank.secondary,
              onPressed: _c.stop,
              icon: KIcons.stop,
              label: l10n.aiScanStop,
            ),
          ),
        ...switch (end) {
          OneTapStopped() => [
              Text(l10n.oneTapStoppedNote,
                  key: const ValueKey('oneTapStopped')),
              const SizedBox(height: 12),
              _ways(context, end, const []),
            ],
          OneTapFailed() => [
              Text(l10n.oneTapFailedNote, key: const ValueKey('oneTapFailed')),
              const SizedBox(height: 12),
              _ways(context, end, const []),
            ],
          final OneTapWriteFailed failed => [
              _writeFailedCard(failed),
              const SizedBox(height: 12),
              _ways(context, end, [
                KritzelButton(
                  key: const ValueKey('oneTapToMaker'),
                  rank: ActionRank.secondary,
                  onPressed: _starting ? null : () => _toMaker(failed),
                  icon: KIcons.storyFromLibrary,
                  label: l10n.createFromLibrary,
                ),
              ]),
            ],
          // Written while the family looked at what a row had made.
          OneTapDone(:final story) => [
              Text(l10n.oneTapDoneNote, key: const ValueKey('oneTapDone')),
              const SizedBox(height: 12),
              _ways(context, end, primaryFirst: true, [
                KritzelButton(
                  key: const ValueKey('oneTapOpenStory'),
                  onPressed: () => _openReview(story),
                  icon: KIcons.storyCreate,
                  label: l10n.oneTapOpenStory,
                ),
              ]),
            ],
          null => const [],
        },
      ]),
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

  /// The ways on after a run that ended while this screen stayed: [first], then "Made
  /// together" when the run has a picture or a story, then "Done".
  Widget _ways(BuildContext context, OneTapEnd? end, List<Widget> first,
          {bool primaryFirst = false}) =>
      Wrap(spacing: 12, runSpacing: 12, children: [
        ...first,
        if (_chainSubject(end) != null)
          KritzelButton(
            key: const ValueKey('oneTapToChain'),
            rank: ActionRank.secondary,
            onPressed: () => _toChain(end, say: false),
            icon: KIcons.madeTogether,
            label: AppLocalizations.of(context).madeTogether,
          ),
        _close(context, first: !primaryFirst),
      ]);

  /// "Done": the screen's first action when the run made a story's way on is not there,
  /// else the smaller one beside it.
  Widget _close(BuildContext context, {bool first = true}) => Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        child: KritzelButton(
          key: const ValueKey('oneTapClose'),
          rank: first ? ActionRank.primary : ActionRank.secondary,
          onPressed: () => Navigator.of(context).pop(),
          label: AppLocalizations.of(context).scanDone,
        ),
      );

  /// What a story from new pictures starts from: one drawn tile each.
  Widget _startTiles(BuildContext context, {required bool canPick}) {
    final l10n = AppLocalizations.of(context);
    final k = componentScaleOf(context);
    final tiles = [
      DrawnTile(
          key: const ValueKey('oneTapTakePhoto'),
          icon: KIcons.scanCamera,
          label: l10n.scanTakePhoto,
          onTap: () => _photos(camera: true)),
      DrawnTile(
          key: const ValueKey('oneTapPickPhotos'),
          icon: KIcons.pictures,
          label: l10n.scanPickPhotos,
          onTap: () => _photos(camera: false)),
      if (canPick)
        DrawnTile(
            key: const ValueKey('oneTapFromMyPictures'),
            icon: KIcons.library,
            label: l10n.oneTapFromMyPictures,
            onTap: _fromMyPictures),
    ];
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(builder: (context, box) {
      const gap = 12.0;
      // All beside each other where each keeps a tile's width, else one under the other.
      final beside = (box.maxWidth - gap * (tiles.length - 1)) / tiles.length;
      final inRow = beside >= 104 * math.min(textScale, 1.3);
      final height = (124 * k + 30 * (textScale - 1)).clamp(124.0, 260.0);
      if (inRow) {
        return SizedBox(
          height: height,
          child: Row(children: [
            for (final (i, tile) in tiles.indexed) ...[
              if (i > 0) const SizedBox(width: gap),
              Expanded(child: tile),
            ],
          ]),
        );
      }
      return Column(children: [
        for (final (i, tile) in tiles.indexed) ...[
          if (i > 0) const SizedBox(height: gap),
          SizedBox(height: height, child: tile),
        ],
      ]);
    });
  }

  /// The row of the step that runs, and which one it was when it was last brought into view.
  final _runningRow = GlobalKey();
  (OneTapStep, int?)? _shownRunning;

  /// Scrolls the running step into view when another step starts.
  void _followRunning() {
    final running = _c.session?.rows
        .where((r) => r.state == OneTapState.running)
        .firstOrNull;
    final now = running == null ? null : (running.step, running.picture);
    if (now == _shownRunning) return;
    _shownRunning = now;
    if (now == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _runningRow.currentContext;
      if (!mounted || row == null) return;
      unawaited(Scrollable.ensureVisible(row,
          alignment: 0.5,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200)));
    });
  }

  /// One step as a [StepRow]; one that made something (or found it there) opens it, the
  /// written story its review.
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
    final (StepStatus state, String? detail) = switch (row.state) {
      OneTapState.waiting => (StepStatus.waiting, null),
      OneTapState.running => (StepStatus.running, null),
      OneTapState.done => (StepStatus.done, null),
      OneTapState.alreadyThere => (StepStatus.alreadyThere, null),
      OneTapState.partly => (StepStatus.partly, l10n.oneTapRowPartsPartly),
      OneTapState.failedOn => (StepStatus.failed, l10n.oneTapRowFailedOn),
      OneTapState.failed => (StepStatus.failed, null),
      OneTapState.stopped => (StepStatus.open, l10n.oneTapRowStopped),
    };
    final canOpen = ref.watch(storiesItemLinksProvider).open != null;
    final VoidCallback? onOpen = switch ((row.made, _c.end)) {
      (ResourceRef(kind: ResourceKind.story), OneTapDone(:final story)) => () =>
          _openReview(story),
      (final made?, _) when canOpen => () => _open(made),
      _ => null,
    };
    return Padding(
      key: row.state == OneTapState.running ? _runningRow : null,
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: StepRow(
        key: ValueKey('oneTapRow-${row.step.name}-${row.picture ?? 'all'}'),
        label: title,
        state: state,
        detail: detail,
        onOpen: onOpen,
      ),
    );
  }
}
