// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show DrawingId, cutFiguresOf, findPartsOf, storyInOneTapProvider;
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceKind, ResourceRef;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart' show StoryId, storyEditingProvider;
import '../../maker/maker.dart' show writingColumn;
import '../../stage_sets/stage_sets.dart'
    show
        ItemLinks,
        StageSetId,
        makeStageSetFromImages,
        stageSetOneTapProvider,
        storiesItemLinksProvider;
import '../domain/made_together_use_case.dart';
import '../domain/one_tap_story_use_case.dart' show FromPictures, FromStageSet;
import 'library_doors.dart' show openOneTap;
import 'one_tap_providers.dart';

/// The name of the route that shows the chain of [subject]. It counts as a thing's page
/// ([ItemLinks.isItemRoute]): a link from it to a page that is open below returns there.
String madeTogetherRouteName(ResourceRef subject) =>
    'item/madeTogether/${subject.kind.name}/${subject.id}';

/// The route of "Made together" for [subject] (a picture or a story).
Route<void> madeTogetherRoute(ResourceRef subject) => themedRoute<void>(
    settings: RouteSettings(name: madeTogetherRouteName(subject)),
    (_) => MadeTogetherScreen(subject: subject));

/// Opens "Made together" for [subject] (a picture or a story).
Future<void> openMadeTogether(BuildContext context, ResourceRef subject) =>
    Navigator.of(context).push(madeTogetherRoute(subject));

/// "Made together" (ADR-0033, decision 5; plan made-together): for one picture or one story
/// the chain picture → figures → mouths and parts → stage set → story → own voices, one
/// [StepRow] each. A done step shows what it made as small pictures, each opening its page
/// through `stories`' door. The row itself opens the one thing, or with several things of a
/// picture's chain their library tab with the filter "From picture" set
/// ([thingsOfPictureProvider]); an open step has one action
/// that starts the flow that does it and comes back here: "Cut figures" (the review), "Find
/// mouths and parts" (which asks for the AI consent itself), "Make a stage set", "Story in
/// one tap" (only where the app offers it: not on a trip from the story maker, not while a
/// run goes on) and "Record voices" (the story editor through `StoryEditing`).
///
/// The page reads what the libraries hold ([MadeTogether]) and follows their changes; it
/// runs nothing by itself and knows nothing of an earlier run's cost or failure.
class MadeTogetherScreen extends ConsumerStatefulWidget {
  const MadeTogetherScreen({super.key, required this.subject});

  /// The picture or story whose chain shows.
  final ResourceRef subject;

  @override
  ConsumerState<MadeTogetherScreen> createState() => _MadeTogetherScreenState();
}

class _MadeTogetherScreenState extends ConsumerState<MadeTogetherScreen> {
  late final MadeTogether _chain = ref.read(madeTogetherProvider);
  StreamSubscription<void>? _changes;
  List<ChainRow>? _rows;
  var _generation = 0;

  /// The first read failed: the page says so and offers to read again (later failures keep
  /// the rows as they were).
  var _unread = false;

  /// One flow at a time: a double tap starts one.
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _changes = _chain.changes.listen((_) => _reload());
    _reload();
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    final List<ChainRow> rows;
    try {
      rows = await _chain.chainOf(widget.subject);
    } on Object {
      // Rows that are shown are kept as they were; the next change reads again. Without
      // rows the page says that it couldn't read, instead of waiting for ever.
      if (mounted && generation == _generation && _rows == null) {
        setState(() => _unread = true);
      }
      return;
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      _rows = rows;
      _unread = false;
    });
  }

  /// Runs the flow of an open step, then reads the chain again.
  Future<void> _do(Future<void> Function() flow) async {
    if (_busy) return;
    _busy = true;
    try {
      await flow();
    } finally {
      _busy = false;
      if (mounted) await _reload();
    }
  }

  bool get _ofPicture => widget.subject.kind == ResourceKind.drawing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = _rows;
    return PaperScreen(
      title: l10n.madeTogether,
      screenId: 'madeTogether',
      actions: [ScreenHint(id: 'madeTogether', text: l10n.hintMadeTogether)],
      body: SizedBox(
        child: switch (rows) {
          null when _unread => writingColumn(Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.madeTogetherUnread,
                      key: const ValueKey('madeTogetherUnread'),
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 16),
                  KritzelButton(
                    key: const ValueKey('madeTogetherRetry'),
                    label: l10n.reviewRetry,
                    icon: KIcons.refresh,
                    rank: ActionRank.secondary,
                    onPressed: () {
                      setState(() => _unread = false);
                      _reload();
                    },
                  ),
                ],
              ),
            )),
          null => const Center(child: CircularProgressIndicator()),
          [] => writingColumn(Padding(
              padding: const EdgeInsets.all(24),
              child: Align(
                alignment: Alignment.topLeft,
                child: Text(l10n.madeTogetherGone,
                    key: const ValueKey('madeTogetherGone'),
                    style: Theme.of(context).textTheme.titleMedium),
              ),
            )),
          // Every row is built (a chain has at most six): a screen reader and a search for
          // a step find it without scrolling first.
          _ => writingColumn(SingleChildScrollView(
              key: const ValueKey('madeTogetherPage'),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(context, rows),
                  for (final row in rows) _row(context, row),
                ],
              ),
            )),
        },
      ),
    );
  }

  /// The row of the page's own picture or story.
  bool _isSelf(ChainRow row) =>
      row.step == (_ofPicture ? ChainStep.picture : ChainStep.story);

  /// What the chain is of: its small picture and its name.
  Widget _header(BuildContext context, List<ChainRow> rows) {
    final self = rows.whereType<ChainDone>().where(_isSelf).firstOrNull;
    final thing = self?.made.firstOrNull;
    if (thing == null) return const SizedBox.shrink();
    final preview = ref.watch(storiesItemLinksProvider).preview;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        if (preview != null) ...[
          SizedBox.square(dimension: 72, child: preview(thing.ref, size: 72)),
          const SizedBox(width: 16),
        ],
        Expanded(
          child: Semantics(
            header: true,
            child: Text(_nameOf(context, thing),
                key: const ValueKey('madeTogetherName'),
                style: Theme.of(context).textTheme.headlineSmall),
          ),
        ),
      ]),
    );
  }

  String _nameOf(BuildContext context, ChainThing thing) {
    final l10n = AppLocalizations.of(context);
    if (thing.title case final title?) return title;
    return switch (thing.ref.kind) {
      ResourceKind.drawing => switch (thing.createdAt) {
          final day? => l10n.pictureOfDay(MaterialLocalizations.of(context)
              .formatMediumDate(day.toLocal())),
          null => l10n.picturePageTitle,
        },
      ResourceKind.figure => l10n.whatNextFigureUnnamed,
      ResourceKind.stageSet => l10n.stageSetUnnamed,
      ResourceKind.story => l10n.storyUnnamed,
      _ => thing.ref.id,
    };
  }

  String _labelOf(AppLocalizations l10n, ChainStep step) => switch (step) {
        ChainStep.picture => _ofPicture ? l10n.chainPicture : l10n.tabImages,
        ChainStep.figures => l10n.tabFigures,
        ChainStep.parts => l10n.chainParts,
        ChainStep.stageSet => l10n.tabStageSets,
        ChainStep.story => _ofPicture ? l10n.tabStories : l10n.chainStory,
        ChainStep.voices => l10n.chainVoices,
      };

  /// The action of [action] on [on], or null when the app doesn't offer that flow here.
  ActionSpec? _actionOf(
      BuildContext context, ChainAction action, ResourceRef? on) {
    if (on == null) return null;
    final l10n = AppLocalizations.of(context);
    final (String label, IconId icon, Future<void> Function()? flow) =
        switch (action) {
      ChainAction.cut => (
          l10n.chainCut,
          KIcons.figureCut,
          () => cutFiguresOf(context, DrawingId(on.id))
        ),
      ChainAction.findParts => (
          l10n.chainFindParts,
          KIcons.parts,
          () => findPartsOf(context, DrawingId(on.id))
        ),
      ChainAction.makeStageSet => (
          l10n.drawingMakeStageSet,
          KIcons.stageSets,
          // Back here, not on the stage set's page: its row shows it then.
          () => makeStageSetFromImages(context, [DrawingId(on.id)],
              showPage: false)
        ),
      ChainAction.oneTap => (
          l10n.storyInOneTap,
          KIcons.storyFromPicture,
          // Only where the app offers "Story in one tap" (its doors are null on a trip from
          // the story maker and while a run goes on); the run's end comes back here.
          switch (on.kind) {
            ResourceKind.stageSet
                when ref.watch(stageSetOneTapProvider) != null =>
              () => openOneTap(context, FromStageSet(StageSetId(on.id)),
                  returnsToChain: true),
            ResourceKind.drawing
                when ref.watch(storyInOneTapProvider) != null =>
              () => openOneTap(context, FromPictures([DrawingId(on.id)]),
                  returnsToChain: true),
            _ => null,
          }
        ),
      ChainAction.record => (
          l10n.chainRecord,
          KIcons.mic,
          () => ref.read(storyEditingProvider).edit(context, StoryId(on.id))
        ),
    };
    if (flow == null) return null;
    return ActionSpec(
        key: ValueKey('chainAction-${action.name}'),
        label: label,
        icon: icon,
        onPressed: () => _do(flow));
  }

  Widget _row(BuildContext context, ChainRow row) {
    final l10n = AppLocalizations.of(context);
    final links = ref.watch(storiesItemLinksProvider);
    final open = links.open;
    final StepStatus state;
    String? detail;
    ActionSpec? action;
    var things = const <ChainThing>[];
    switch (row) {
      // Cutting beside a one-tap run on the picture waits for it, as on the picture's page.
      case ChainOpen(action: ChainAction.cut, :final on?)
          when ref.watch(oneTapPicturesProvider).contains(DrawingId(on.id)):
        state = StepStatus.waiting;
        detail = l10n.chainAfterOneTap;
      case ChainOpen(:final ready):
        state = ready ? StepStatus.open : StepStatus.waiting;
        if (ready) {
          action = _actionOf(context, row.action, row.on);
        } else {
          detail = row.step == ChainStep.voices
              ? l10n.chainAfterStory
              : l10n.chainAfterFigures;
        }
      case ChainDone(:final made, :final partly, :final count, :final total):
        state = partly ? StepStatus.partly : StepStatus.done;
        detail = switch (row.step) {
          ChainStep.figures => l10n.pictureFigureCount(made.length),
          ChainStep.parts => total == 0
              ? l10n.chainPartsNone
              : l10n.chainPartsCount(count ?? 0, total ?? 0),
          ChainStep.voices => l10n.chainVoicesCount(count ?? 0, total ?? 0),
          _ => null,
        };
        if (row.action case final rest?) {
          action = _actionOf(context, rest, row.on);
        }
        // The family's recordings are heard in the story, not on a page of this chain.
        things = [
          for (final thing in made)
            if (thing.ref.kind != ResourceKind.recording) thing,
        ];
    }
    final ofPicture = _ofPicture ? ref.watch(thingsOfPictureProvider) : null;
    // One thing: the row opens it. Several that come from the page's picture: the row opens
    // their library tab with only those; each tile still opens its own thing.
    final VoidCallback? onOpen = switch (things) {
      [final only] when open != null => () =>
          _do(() => open(context, only.ref)),
      [final first, _, ...] when ofPicture != null => () => _do(() =>
          ofPicture(context, first.ref.kind, DrawingId(widget.subject.id))),
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        key: ValueKey('chainRow-${row.step.name}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepRow(
            label: _labelOf(l10n, row.step),
            state: state,
            detail: detail,
            onOpen: onOpen,
            action: action,
          ),
          // The page's own picture or story shows in the heading.
          if (things.isNotEmpty && !_isSelf(row))
            Padding(
              padding: const EdgeInsets.only(left: 48, top: 2),
              child: SizedBox(
                height: 92,
                // Every tile is built, also one past the edge: a screen reader finds it.
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final thing in things)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: SizedBox(
                          width: 88,
                          height: 92,
                          child: LinkTile(
                            key: ValueKey(
                                'chainThing-${thing.ref.kind.name}-${thing.ref.id}'),
                            title: _nameOf(context, thing),
                            picture: links.preview?.call(thing.ref, size: 56),
                            onOpen: open == null
                                ? null
                                : () => _do(() => open(context, thing.ref)),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
