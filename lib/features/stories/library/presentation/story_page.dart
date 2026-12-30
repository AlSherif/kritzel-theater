// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/parent_gate.dart';
import '../../../../core/widgets/used_in.dart';
import '../../../../core/widgets/close_route.dart';
import '../../../../core/widgets/made_together_link.dart';
import '../../stage_sets/stage_sets.dart'
    show
        stageSetLibraryProvider,
        storiesItemLinksProvider,
        storiesMadeTogetherProvider;
import '../domain/story.dart';
import '../domain/story_fields.dart';
import '../domain/story_library.dart';
import 'report_story.dart';
import 'story_audience_chip.dart';
import 'story_editing.dart';
import 'story_providers.dart';
import 'story_stage.dart';

/// Opens story [story] somewhere else (wired by the app: the writer's review, "Make a new story
/// from this").
/// Completes when what it opened is closed again (the tab opens one thing at a time).
typedef OpenStory = Future<void> Function(BuildContext context, StoryId story);

/// What a story's page can start in the writer (wired by the app, as the Stories tab's doors
/// are): each null door leaves its action out, as on a trip from the story maker.
final class StoryDoors {
  const StoryDoors({this.onOpenDraft, this.onMakeNewFrom, this.onTranslate});

  /// A draft's page is its review. Null: a draft shows the page every story has.
  final OpenStory? onOpenDraft;

  /// "Make a new story from this".
  final OpenStory? onMakeNewFrom;

  /// "Translate into …".
  final OpenStory? onTranslate;
}

/// Opens the page of the story [id] (ADR-0033: the one opener of a story's page): the review
/// for a draft, when [doors] has it, else [StoryPage]. Nothing when the story is gone.
Future<void> openStory(BuildContext context, StoryId id,
    {StoryDoors doors = const StoryDoors()}) async {
  markOpened(context, ResourceRef(ResourceKind.story, id.value));
  if (doors.onOpenDraft case final openDraft?) {
    final library = ProviderScope.containerOf(context, listen: false)
        .read(storyLibraryProvider);
    var draft = false;
    try {
      draft = (await library.stories())
          .any((s) => s.id == id && s.isDraft && s.problem == null);
    } on Object {
      // Shown by its page, which says what can't be read.
    }
    if (!context.mounted) return;
    if (draft) return openDraft(context, id);
  }
  await Navigator.of(context).push(MaterialPageRoute<void>(
      settings: ItemLinks.routeOf(ResourceRef(ResourceKind.story, id.value)),
      builder: (_) => StoryPage(story: id, doors: doors)));
}

/// A story's page (plan item-pages-and-links), built on [ItemPage]. What it is: its first
/// source picture (or paper), its title, language, day and marks. What it was made from: its
/// stage sets, figures and pictures ([StoryMadeFrom]), each opened through `stories`' door
/// (ADR-0033). What you can do: "Play" first, then "Edit"; under "more" "Make a new story from
/// this", "Translate into …", "Report this" and, last, delete behind the parent gate. A story
/// of a newer app version or a damaged one shows, but doesn't play.
class StoryPage extends ConsumerStatefulWidget {
  const StoryPage(
      {super.key, required this.story, this.doors = const StoryDoors()});

  final StoryId story;
  final StoryDoors doors;

  @override
  ConsumerState<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends ConsumerState<StoryPage> {
  late final StoryLibrary _library = ref.read(storyLibraryProvider);
  StreamSubscription<void>? _changes;
  ({StorySummary summary, Story? whole, int basedOn})? _loaded;
  var _generation = 0;
  var _gone = false;
  // One show, one editor at a time: a double tap opens one.
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _changes = _library.changes.listen((_) => _reload());
    _reload();
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    try {
      final stories = await _library.stories();
      final summary = stories.where((s) => s.id == widget.story).firstOrNull;
      Story? whole;
      if (summary != null && summary.problem == null) {
        try {
          whole = await _library.story(summary.id);
        } on Object {
          // Shown by its row only.
        }
      }
      if (!mounted || generation != _generation) return;
      if (summary == null) {
        // Deleted (here or elsewhere): the page has nothing to show.
        if (!_gone) {
          _gone = true;
          closeOwnRoute(context);
        }
        return;
      }
      setState(() => _loaded = (
            summary: summary,
            whole: whole,
            basedOn: stories
                .where((s) => s.basedOn == summary.id && s.id != summary.id)
                .length,
          ));
    } on Object {
      // Kept as it was; the next change reads again.
    }
  }

  Future<void> _once(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final loaded = _loaded;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.storyPageTitle)),
      body: SafeArea(
        child: loaded == null
            ? const Center(child: CircularProgressIndicator())
            : _page(context, loaded.summary, loaded.whole, loaded.basedOn),
      ),
    );
  }

  Widget _page(
      BuildContext context, StorySummary story, Story? whole, int basedOn) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final doors = widget.doors;
    final id = story.id;
    final problem = switch (story.problem) {
      StoryRowProblem.newerVersion => l10n.storyNeedsUpdate,
      StoryRowProblem.outdated => l10n.storyOutdated,
      StoryRowProblem.damaged => l10n.storyDamaged,
      null => null,
    };
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(story.createdAt.toLocal());
    return ItemPage(
      key: const ValueKey('storyPage'),
      picture: AspectRatio(
          aspectRatio: 4 / 3,
          child: StoryPicture(source: story.sources.firstOrNull)),
      about: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(story.title.isEmpty ? l10n.storyUnnamed : story.title,
              key: const ValueKey('storyName'),
              style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('${storyLanguageName(l10n, story.language)} · $date',
              style: theme.textTheme.bodyMedium),
          if (problem != null ||
              story.madeByNewerVersion ||
              story.audience != null ||
              story.marks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (story.audience case final audience?)
                    StoryAudienceChip(audience),
                  // Only the marks this version knows show; others are kept (ADR-0026).
                  for (final mark in story.marks)
                    if (mark == SystemMark.draft)
                      Chip(
                          avatar: const Icon(Icons.edit_note),
                          label: Text(l10n.markDraft))
                    else if (mark == SystemMark.sample)
                      Chip(
                          avatar: const Icon(Icons.star_outline),
                          label: Text(l10n.markSample)),
                  if (problem != null)
                    Text(problem, key: const ValueKey('storyPageProblem'))
                  else if (story.madeByNewerVersion)
                    Text(l10n.storyMadeByNewerVersion),
                ]),
          ],
        ],
      ),
      belongsTo: [
        if (whole != null)
          StoryMadeFrom(
              key: ValueKey('storyMadeFrom-${story.updatedAt}'), story: whole),
        // The chain from its pictures to its voices (plan made-together).
        if (ref.watch(storiesMadeTogetherProvider) case final together?)
          MadeTogetherLink(
              onOpen: () =>
                  together(context, ResourceRef(ResourceKind.story, id.value))),
      ],
      primary: ActionSpec(
          key: const ValueKey('storyPagePlay'),
          label: l10n.playStory,
          icon: KIcons.play,
          onPressed: problem != null
              ? null
              : () => _once(
                  () => ref.read(storyStageProvider).playStory(context, id))),
      actions: [
        if (problem == null)
          ActionSpec(
              key: const ValueKey('storyPageEdit'),
              label: l10n.editStory,
              icon: KIcons.edit,
              rank: ActionRank.secondary,
              onPressed: () => _once(
                  () => ref.read(storyEditingProvider).edit(context, id))),
      ],
      more: [
        if (doors.onMakeNewFrom case final make? when problem == null)
          ActionSpec(
              key: const ValueKey('storyPageMakeNewFrom'),
              label: l10n.makeNewFromStory,
              icon: KIcons.versions,
              onPressed: () => _once(() => make(context, id))),
        if (doors.onTranslate case final translate? when problem == null)
          ActionSpec(
              key: const ValueKey('storyPageTranslate'),
              label: storyTranslateLabel(l10n, story.language),
              icon: KIcons.translate,
              onPressed: () => _once(() => translate(context, id))),
        if (whole != null)
          ActionSpec(
              key: const ValueKey('storyPageReport'),
              label: l10n.reportThis,
              icon: KIcons.report,
              onPressed: () => reportStory(context, whole)),
        ActionSpec(
            key: const ValueKey('storyPageDelete'),
            label: l10n.delete,
            icon: KIcons.delete,
            onPressed: () async {
              if (await confirmByParent(context,
                  action: l10n.deleteStoryQuestion,
                  detail:
                      basedOn == 0 ? null : l10n.deleteStoryBasedOn(basedOn))) {
                // The reload finds it gone and closes the page.
                await _library.delete(id);
              }
            }),
      ],
    );
  }
}

/// The language [tag]'s name ("German", "English"), or the tag itself.
String storyLanguageName(AppLocalizations l10n, String tag) => switch (tag) {
      'de' => l10n.storyLanguageGerman,
      'en' => l10n.storyLanguageEnglish,
      _ => tag.toUpperCase(),
    };

/// "Translate into English" / "Ins Deutsche übersetzen" for a story in [language].
String storyTranslateLabel(AppLocalizations l10n, String language) =>
    translationTargetOf(language) == 'de'
        ? l10n.translateIntoGerman
        : l10n.translateIntoEnglish;

typedef _From = ({
  List<(ResourceRef, String)> stageSets,
  List<(ResourceRef, String)> figures,
  List<(ResourceRef, String)> pictures,
});

/// What [story] was made from, as rows of links (plan item-pages-and-links): its stage sets,
/// the figures that play, and its source pictures, each with a small picture and its name,
/// opened through `stories`' door (ADR-0033). What is gone from the library is left out; a
/// story made from nothing in the library shows nothing. Shown on the story's page and in the
/// story review.
class StoryMadeFrom extends ConsumerStatefulWidget {
  const StoryMadeFrom({super.key, required this.story});

  final Story story;

  @override
  ConsumerState<StoryMadeFrom> createState() => _StoryMadeFromState();
}

class _StoryMadeFromState extends ConsumerState<StoryMadeFrom> {
  _From? _from;
  StreamSubscription<void>? _changes;
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    // A figure put back or renamed elsewhere shows here at once.
    _changes = ref.read(figureCatalogProvider).changes.listen((_) => _read());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Here, not in initState: the names are in the screen's language.
    _read();
  }

  @override
  void didUpdateWidget(StoryMadeFrom old) {
    super.didUpdateWidget(old);
    if (!identical(old.story, widget.story)) _read();
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    final generation = ++_generation;
    final story = widget.story;
    final facts = StoryListing(
        StorySummary(
            id: story.id,
            title: story.title,
            language: story.language,
            createdAt: story.createdAt,
            updatedAt: story.updatedAt),
        story: story);
    final l10n = AppLocalizations.of(context);
    final stageSets = <(ResourceRef, String)>[];
    final figures = <(ResourceRef, String)>[];
    final pictures = <(ResourceRef, String)>[];
    try {
      final catalog = ref.read(figureCatalogProvider);
      if (facts.stageSets.isNotEmpty) {
        final library = ref.read(stageSetLibraryProvider);
        for (final set in await library.stageSets()) {
          if (facts.stageSets.contains(set.id.value)) {
            stageSets.add((
              ResourceRef(ResourceKind.stageSet, set.id.value),
              set.title ?? l10n.stageSetUnnamed
            ));
          }
        }
      }
      for (final id in facts.figures) {
        final figure = await catalog.figure(FigureId(id));
        if (figure == null || figure.isPlate) continue;
        figures.add((
          ResourceRef(ResourceKind.figure, id),
          figure.name ?? roleLabel(l10n, figure.defaultRole)
        ));
      }
      final drawings = <Drawing>[];
      final titles = <DrawingId, String>{};
      for (final source in story.sources) {
        final drawing = await catalog.drawing(DrawingId(source.id));
        if (drawing == null || scannedDrawings([drawing]).isEmpty) continue;
        drawings.add(drawing);
        final title = (await catalog.drawingMetadata(drawing.id))
            ?.description
            ?.title
            ?.trim();
        if (title != null && title.isNotEmpty) titles[drawing.id] = title;
      }
      if (!mounted) return;
      final labels = pictureLabelsOf(context, drawings, titles);
      for (final drawing in drawings) {
        pictures.add((
          ResourceRef(ResourceKind.drawing, drawing.id.value),
          labels[drawing.id.value] ?? l10n.libraryOtherDrawing
        ));
      }
    } on Object {
      // Shown as far as read.
    }
    if (!mounted || generation != _generation) return;
    setState(() =>
        _from = (stageSets: stageSets, figures: figures, pictures: pictures));
  }

  @override
  Widget build(BuildContext context) {
    final from = _from;
    if (from == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final links = ref.watch(storiesItemLinksProvider);
    Widget row(String key, String label, List<(ResourceRef, String)> items) =>
        RelationRow(
          key: ValueKey(key),
          label: label,
          items: [
            for (final (item, title) in items)
              LinkTile(
                key: ValueKey('$key-${item.id}'),
                title: title,
                picture: links.preview?.call(item),
                onOpen: switch (links.open) {
                  final open? => () => open(context, item),
                  null => null,
                },
              ),
          ],
        );
    final rows = [
      if (from.stageSets.isNotEmpty)
        row('storyStageSets', l10n.tabStageSets, from.stageSets),
      if (from.figures.isNotEmpty)
        row('storyFigures', l10n.tabFigures, from.figures),
      if (from.pictures.isNotEmpty)
        row('storyPictures', l10n.tabImages, from.pictures),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('storyMadeFrom'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
            header: true,
            child: Text(l10n.itemMadeFrom,
                style: Theme.of(context).textTheme.titleMedium)),
        for (final r in rows) ...[const SizedBox(height: 8), r],
      ],
    );
  }
}

/// A story's first source picture as the library shows it, or paper when it has none or the
/// picture is gone.
class StoryPicture extends ConsumerStatefulWidget {
  const StoryPicture({super.key, required this.source});

  final DrawingRef? source;

  @override
  ConsumerState<StoryPicture> createState() => _StoryPictureState();
}

class _StoryPictureState extends ConsumerState<StoryPicture> {
  late Future<Drawing?> _drawing = _find();

  Future<Drawing?> _find() async {
    final source = widget.source;
    if (source == null) return null;
    try {
      return await ref
          .read(figureCatalogProvider)
          .drawing(DrawingId(source.id));
    } catch (_) {
      return null;
    }
  }

  @override
  void didUpdateWidget(StoryPicture old) {
    super.didUpdateWidget(old);
    if (old.source != widget.source) _drawing = _find();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Drawing?>(
        future: _drawing,
        builder: (context, snapshot) => switch (snapshot.data) {
          final drawing? => DrawingThumbnail(drawing: drawing),
          null => const _Paper(),
        },
      );
}

/// The paper placeholder of a story without a picture.
class _Paper extends StatelessWidget {
  const _Paper();

  @override
  Widget build(BuildContext context) => Card(
        key: const ValueKey('storyPaper'),
        color: const Color(0xFFFFF8E7),
        child: Center(
          child: Icon(Icons.auto_stories,
              size: 48, color: Theme.of(context).colorScheme.primary),
        ),
      );
}

/// A story's picture as a link shows it (ADR-0033: the preview `stories` gives the shell): its
/// first source picture, or paper.
class StoryPreview extends ConsumerWidget {
  const StoryPreview({super.key, required this.story});

  final StoryId story;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      FutureBuilder<List<StorySummary>>(
        future: _summaries(ref),
        builder: (context, snapshot) => StoryPicture(
            source: snapshot.data
                ?.where((s) => s.id == story)
                .firstOrNull
                ?.sources
                .firstOrNull),
      );

  Future<List<StorySummary>> _summaries(WidgetRef ref) async {
    try {
      return await ref.read(storyLibraryProvider).stories();
    } on Object {
      return const [];
    }
  }
}
