// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/usage_unknown.dart';
import '../../../../core/widgets/full_sheet.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_library.dart';
import 'show_stage.dart';
import 'stage_set_ai.dart';
import 'stage_set_canvas.dart';
import 'stage_set_editor_screen.dart';
import 'stage_set_users.dart';
import 'stage_sets_providers.dart';

/// Plays a show with a stage set (wired by the app: the try-on-stage screen).
typedef TryStageSet = void Function(BuildContext context, StageSetId stageSet);

/// "Make a story" on a stage set (wired by the app: the writer's maker, pre-filled; plan
/// prompt-screen, Decision 1).
typedef MakeStoryOnStageSet = void Function(
    BuildContext context, StageSetId stageSet);

/// The Stage sets tab's view, kept while the app runs.
final stageSetsViewProvider =
    NotifierProvider<LibraryViewNotifier, LibraryView>(LibraryViewNotifier.new);

/// The image the Stage sets tab's by-image view starts at; gone with the library screen, which
/// keeps it alive.
final stageSetsFocusProvider =
    NotifierProvider.autoDispose<LibraryFocusNotifier, DrawingId?>(
        LibraryFocusNotifier.new);

/// Opens the Stage sets tab's by-image view at [drawing] (the app switches the tab).
void showStageSetsOf(WidgetRef ref, DrawingId drawing) {
  ref.read(stageSetsViewProvider.notifier).choose(LibraryView.byDrawing);
  ref.read(stageSetsFocusProvider.notifier).focus(drawing);
}

typedef _Contents = ({
  List<StageSet> stageSets,
  List<Drawing> drawings,
  Map<FigureId, Figure> figures,
  List<TagCount> tags,
  Map<StageSetId, DateTime> analysed,
});

SliverGridDelegate _grid(BuildContext context) =>
    libraryGridOf(context, extent: 280, childAspectRatio: 1.3);

/// The library's stage sets (a tab body without a Scaffold; the app shell hosts it, ADR-0015):
/// "New stage set" and the stage sets, all together, by the drawing of their background plate
/// or by tag. A stage set with several screens shows an "N screens" badge, one the AI
/// described a small mark. A stage set's sheet edits its tags and offers try on stage, "Play
/// through" (several screens), "Make a story" (plan prompt-screen), edit, "Let the AI describe
/// this stage set" (plan stage-set-drafts), duplicate and edit, rename and delete (behind the
/// parent gate). With [addToStory] (the library opened from the story maker, plan
/// story-types-b-c) "Make a story" reads "Add to my story" and adds the stage set to that story.
class StageSetsTab extends ConsumerStatefulWidget {
  const StageSetsTab(
      {super.key, this.onTry, this.onMakeStory, this.addToStory = false});

  /// Null: no "try on stage" action.
  final TryStageSet? onTry;

  /// Null: no "Make a story" action.
  final MakeStoryOnStageSet? onMakeStory;

  /// Whether [onMakeStory] adds to the story being made ("Add to my story").
  final bool addToStory;

  @override
  ConsumerState<StageSetsTab> createState() => _StageSetsTabState();
}

class _StageSetsTabState extends ConsumerState<StageSetsTab>
    with AutomaticKeepAliveClientMixin {
  late final StageSetLibrary _stageSets = ref.read(stageSetLibraryProvider);
  late final FigureCatalog _library = ref.read(figureCatalogProvider);
  final _subscriptions = <StreamSubscription<void>>[];
  var _generation = 0;
  _Contents? _contents;
  var _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Reloads after a change of stage sets and of figures (tiles show their sprites).
    _subscriptions
      ..add(_stageSets.changes.listen((_) => _reload()))
      ..add(_library.changes.listen((_) => _reload()));
    _reload();
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final contents = (
        stageSets: await _stageSets.stageSets(),
        drawings: await _library.drawings(),
        figures: {
          for (final f in await _library.figures(withPlates: true)) f.id: f
        },
        tags: await _stageSets.allTags(),
        analysed: await _stageSets.analysedStageSets(),
      );
      if (!mounted || generation != _generation) return;
      setState(() => _contents = contents);
    } catch (_) {
      // A failed reload keeps the contents shown before.
      if (!mounted || generation != _generation) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final view = ref.watch(stageSetsViewProvider);
    final focus = ref.watch(stageSetsFocusProvider);
    final contents = _contents;
    if (contents == null) {
      return _failed
          ? const SizedBox.shrink()
          : const Center(child: CircularProgressIndicator());
    }
    return _body(context, view, focus, contents);
  }

  /// The drawing of [set]'s first screen's plate; null on paper (or a plate that is gone).
  DrawingId? _drawingOf(StageSet set, _Contents contents) =>
      switch (set.screens.first.base) {
        PlateScreenBase(:final plate) =>
          contents.figures[FigureId(plate.id)]?.drawing,
        PaperScreenBase() => null,
      };

  Widget _body(BuildContext context, LibraryView view, DrawingId? focus,
      _Contents contents) {
    final l10n = AppLocalizations.of(context);
    final byId = {for (final d in contents.drawings) d.id: d};
    Widget tile(StageSet set) => _StageSetTile(
          key: ValueKey('stageSet-${set.id.value}'),
          stageSet: set,
          figures: contents.figures,
          analysed: contents.analysed.containsKey(set.id),
          label: set.title ?? l10n.stageSetUnnamed,
          onTap: () => _actions(context, set, contents),
        );
    Widget empty() => libraryEmpty(
        context, l10n.stageSetNone, const ValueKey('libraryNoStageSets'));
    final List<Widget> body;
    if (contents.stageSets.isEmpty) {
      body = [SliverFillRemaining(hasScrollBody: false, child: empty())];
    } else {
      switch (view) {
        case LibraryView.all || LibraryView.byStory:
          body = [
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverGrid.builder(
                gridDelegate: _grid(context),
                itemCount: contents.stageSets.length,
                itemBuilder: (context, index) =>
                    tile(contents.stageSets[index]),
              ),
            ),
          ];
        case LibraryView.byDrawing:
          final sections = groupByDrawing<DrawingId, StageSet>(
            [
              for (final d in scannedDrawings(contents.drawings)) d.id,
            ],
            contents.stageSets,
            (set) => _drawingOf(set, contents),
            first: focus,
          );
          body = [
            for (final (:key, :items) in sections)
              ...librarySection(
                  'stageSetSection-${key?.value ?? 'paper'}',
                  key == null || byId[key] == null
                      ? libraryLabelHeader(
                          context, Icons.crop_landscape, l10n.libraryEmptyPaper)
                      : libraryDrawingHeader(context, byId[key]!),
                  [for (final set in items) tile(set)],
                  _grid(context)),
          ];
        case LibraryView.byTag:
          final sections = groupByTag(contents.stageSets, (s) => s.tags);
          body = [
            for (final (:key, :items) in sections)
              ...librarySection(
                  key == null
                      ? 'stageSetSection-noTag'
                      : 'stageSetSection-tag-$key',
                  libraryLabelHeader(
                      context,
                      key == null ? Icons.label_off : Icons.sell,
                      key ?? l10n.libraryNoTag),
                  [for (final set in items) tile(set)],
                  _grid(context)),
          ];
      }
    }
    final focusNothing = focus != null &&
        view == LibraryView.byDrawing &&
        !contents.stageSets.any((set) => _drawingOf(set, contents) == focus);
    // A new focus starts at the top, where its image now is.
    return KeyedSubtree(
        key: ValueKey(focus),
        child: CustomScrollView(
          key: const ValueKey('libraryStageSets'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              sliver: SliverToBoxAdapter(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      key: const ValueKey('newStageSet'),
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 64)),
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => const StageSetEditorScreen())),
                      icon: const Icon(Icons.add, size: 32),
                      label: Text(l10n.stageSetNew),
                    ),
                    LibraryViewChooser(
                        tab: 'stageSets', provider: stageSetsViewProvider),
                  ],
                ),
              ),
            ),
            if (focusNothing) libraryFocusNothing(context),
            ...body,
          ],
        ));
  }

  Future<void> _actions(
      BuildContext context, StageSet set, _Contents contents) async {
    final l10n = AppLocalizations.of(context);
    // Read before waiting: the tab may be gone once the sheet closes.
    final usage = ref.read(stageSetUsageProvider);
    final action = await showFullSheet<String>(
      context,
      closeKey: 'stageSetSheetClose',
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TagEditor(
                  key: const ValueKey('stageSetTags'),
                  tags: set.tags,
                  suggestions: contents.tags,
                  onChanged: (tags) async =>
                      (await _stageSets.setTags(set.id, tags)).tags,
                ),
              ),
              if (widget.onTry != null)
                libraryActionTile(
                    context, 'stageSetTry', Icons.theaters, l10n.tryOnStage),
              if (set.screens.length > 1)
                libraryActionTile(context, 'stageSetPlayThrough',
                    Icons.play_circle, l10n.stageSetPlayThrough),
              if (widget.onMakeStory != null)
                libraryActionTile(
                    context,
                    'stageSetMakeStory',
                    widget.addToStory ? Icons.playlist_add : Icons.auto_stories,
                    widget.addToStory ? l10n.tripAddToStory : l10n.makeStory),
              libraryActionTile(
                  context, 'stageSetEdit', Icons.edit, l10n.layoutEdit),
              libraryActionTile(context, 'stageSetDescribe', Icons.auto_awesome,
                  l10n.stageSetDescribe),
              libraryActionTile(context, 'stageSetDuplicate', Icons.copy,
                  l10n.layoutDuplicate),
              libraryActionTile(context, 'stageSetRename',
                  Icons.drive_file_rename_outline, l10n.layoutRename),
              libraryActionTile(
                  context, 'stageSetDelete', Icons.delete_outline, l10n.delete),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    switch (action) {
      case 'stageSetTry':
        widget.onTry?.call(context, set.id);
      case 'stageSetMakeStory':
        widget.onMakeStory?.call(context, set.id);
      case 'stageSetPlayThrough':
        final messenger = ScaffoldMessenger.of(context);
        try {
          // Re-read: the sheet may have changed it.
          final current = await _stageSets.stageSet(set.id) ?? set;
          if (!context.mounted) return;
          await ref.read(showStageProvider).playStageSet(context, current,
              available: (f) => contents.figures.containsKey(FigureId(f.id)));
        } catch (_) {
          messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
        }
      case 'stageSetDescribe':
        // Re-read: the sheet may have changed it.
        final current = await _stageSets.stageSet(set.id) ?? set;
        if (!context.mounted) return;
        final described = await describeStageSetWithAi(context, ref, current);
        if (described == null || !described.check || !context.mounted) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => StageSetEditorScreen(
                stageSet: described.set, showDescription: true)));
      case 'stageSetEdit' || 'stageSetDuplicate':
        // Re-read: the sheet may have changed its tags.
        final current = await _stageSets.stageSet(set.id) ?? set;
        if (!context.mounted) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => StageSetEditorScreen(
                stageSet: current, copy: action == 'stageSetDuplicate')));
      case 'stageSetRename':
        final title = await askLibraryName(context, set.title ?? '',
            label: l10n.stageSetTitle,
            maxLength: typedStageTextLimit(
                StageSetLimits.maxTypedNameLength, set.title));
        if (title != null) {
          // Re-read: the stage set may have changed while the dialog was open.
          final current = await _stageSets.stageSet(set.id);
          if (current != null) {
            await _stageSets.save(current.withChanges(title: title));
          }
        }
      case 'stageSetDelete':
        // Its stories play paper where it was (ADR-0022, Decision 10).
        final List<ResourceUse> uses;
        try {
          uses = await storiesUsing(
              usage, [ResourceRef(ResourceKind.stageSet, set.id.value)],
              failOnUnknown: true);
        } on UsageUnknown {
          // Not deleted without knowing which stories play it (review D6).
          if (context.mounted) showUsageUnknown(context);
          return;
        }
        if (!context.mounted) return;
        if (await confirmByParent(context,
            action: l10n.deleteStageSetQuestion,
            detail: usedInDetail(l10n, uses))) {
          await _stageSets.delete(set.id);
        }
    }
  }
}

/// A stage set's tile: its first screen's live look (base and every placed figure, so live
/// figures show and a changed figure is never shown stale), with an "N screens" badge.
class _StageSetTile extends StatelessWidget {
  const _StageSetTile({
    super.key,
    required this.stageSet,
    required this.figures,
    this.analysed = false,
    required this.label,
    required this.onTap,
  });

  final StageSet stageSet;
  final Map<FigureId, Figure> figures;

  /// The AI described it (a small mark, as on an analysed image).
  final bool analysed;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: StageFrame.aspectRatio,
                  child: ScreenCountBadge(
                    screens: stageSet.screens.length,
                    child: StageSetCanvas(
                        screen: stageSet.screens.first, figures: figures),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Icon(Icons.landscape),
                  const SizedBox(width: 6),
                  Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
                  if (analysed) _AnalysedMark(stageSet.id),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small "described by the AI" mark on a stage set's card.
class _AnalysedMark extends StatelessWidget {
  const _AnalysedMark(this.id);

  final StageSetId id;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = AppLocalizations.of(context).stageSetDescribed;
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        child: Container(
          key: ValueKey('stageSetAnalysedMark-${id.value}'),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            shape: BoxShape.circle,
            border: Border.all(color: colors.onSecondaryContainer),
          ),
          child: Icon(Icons.auto_awesome,
              size: 18, color: colors.onSecondaryContainer),
        ),
      ),
    );
  }
}
