// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show ScreenHint;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../../script/script.dart';
import '../../stage_sets/stage_sets.dart';
import '../../writing/writing.dart';
import 'playbill.dart';
import 'story_maker_controller.dart';
import 'story_maker_screen.dart';
import 'translate_story_screen.dart';
import 'unsuitable_places.dart';
import 'writing_widgets.dart';

/// The review of a written story (plan prompt-screen, Decision 4): its title (editable), the
/// question per painted figure the story casts, who plays (each role's figure), what happens
/// (the outline), then the scenes as cards (the screen, the lines in order, the stage wish
/// small) with a change field each and one for the whole story; "Play the story" plays the
/// draft in the theater ([StoryStage.playDraft]); "Edit" opens the stored draft in the story
/// editor ([StoryEditing], plan record-in-place) and shows it as edited afterwards; "Change the
/// story" sends one change round
/// (send notice, consent and cost gate first); "Done" makes it a normal story; "Write again"
/// goes back to the maker with the same inputs; "Make a new story from this", "Translate into …"
/// (plan versions-and-translation) and "Throw away
/// this draft" (a plain Yes/No, no parent gate: the family's unfinished work). Leaving keeps
/// the draft. Takes over [controller] (and disposes it).
class StoryReviewScreen extends ConsumerStatefulWidget {
  const StoryReviewScreen({super.key, required this.controller});

  final StoryMakerController controller;

  @override
  ConsumerState<StoryReviewScreen> createState() => _StoryReviewScreenState();
}

/// Opens [story] (a draft) in the review where the family left it.
Future<void> openStoryInReview(BuildContext context, Story story) =>
    Navigator.of(context).push(storyReviewRoute(context, story));

/// The route of [story]'s review (a draft), for a screen the review replaces.
Route<void> storyReviewRoute(BuildContext context, Story story) {
  final container = ProviderScope.containerOf(context, listen: false);
  final controller = StoryMakerController(
    writer: container.read(writeStoryProvider),
    library: container.read(storyLibraryProvider),
    stageSets: container.read(stageSetLibraryProvider),
    inputs: MakerInputs.ofBrief(story.brief ?? StoryBrief(),
        language: story.language, sources: story.sources, marks: story.marks),
  );
  unawaited(controller.open(story));
  // Named as the story's page (ADR-0033): a link to the draft returns to this review
  // instead of opening a second one over it.
  return MaterialPageRoute<void>(
      settings:
          ItemLinks.routeOf(ResourceRef(ResourceKind.story, story.id.value)),
      builder: (_) => StoryReviewScreen(controller: controller));
}

/// The longest title the family types in the review (the writer is asked for 40; a stored
/// title may be longer, up to the stored limit).
const maxReviewTitleLength = 60;

class _StoryReviewScreenState extends ConsumerState<StoryReviewScreen> {
  StoryMakerController get _c => widget.controller;
  late final _title = TextEditingController(text: _c.story?.title ?? '');
  final _titleFocus = FocusNode();
  final _sceneFields = <String, TextEditingController>{};
  final _whole = TextEditingController();
  final _wholeFocus = FocusNode();
  final _sceneFocus = <String, FocusNode>{};
  var _playing = false;
  Map<StageSetId, StageSet> _sets = const {};
  Map<FigureId, Figure> _figures = const {};

  /// Whether [_figures] was read (until then no role is said to have lost its figure).
  bool _figuresRead = false;
  StoryRequest? _request;

  @override
  void initState() {
    super.initState();
    _c.addListener(_changed);
    _titleFocus.addListener(() {
      if (!_titleFocus.hasFocus) _rename();
    });
    _load();
  }

  @override
  void dispose() {
    _c.removeListener(_changed);
    _c.dispose();
    _title.dispose();
    _titleFocus.dispose();
    _whole.dispose();
    _wholeFocus.dispose();
    for (final c in _sceneFields.values) {
      c.dispose();
    }
    for (final f in _sceneFocus.values) {
      f.dispose();
    }
    super.dispose();
  }

  String? _lastTitle;
  Story? _loadedFor;

  void _changed() {
    if (!mounted) return;
    final story = _c.story;
    final title = story?.title;
    // A change round may retitle the story; the field follows unless the family is typing.
    if (title != null && title != _lastTitle && !_titleFocus.hasFocus) {
      _title.text = title;
    }
    _lastTitle = title;
    setState(() {});
    // A new story (or one changed by a round, or a painted figure taken out): read again.
    if (!identical(story, _loadedFor)) _load();
  }

  Future<void> _load() async {
    _loadedFor = _c.story;
    try {
      final sets = await ref.read(stageSetLibraryProvider).stageSets();
      final figures =
          await ref.read(figureCatalogProvider).figures(withPlates: true);
      final request = switch (await _c.request()) {
        StoryRequestReady(:final request) => request,
        _ => null,
      };
      if (!mounted) return;
      setState(() {
        _sets = {for (final s in sets) s.id: s};
        _figures = {for (final f in figures) f.id: f};
        _figuresRead = true;
        _request = request;
      });
    } on Object {
      // The cards show what they can.
    }
  }

  /// The cut-out with the library id [id], or null (gone, not read yet, or a plate).
  Figure? _cutOut(String id) => switch (_figures[FigureId(id)]) {
        final figure? when !figure.isPlate => figure,
        _ => null,
      };

  /// A tap on a role in the cast: open its figure's page, or "Not a figure" (the one way
  /// everywhere, `putFigureBack`). The draft stays as it is afterwards (Decision 9): the role
  /// is then said to have no picture.
  Future<void> _roleActions(CastMember member) async {
    final figure = _cutOut(member.figure.id);
    if (figure == null) return;
    final l10n = AppLocalizations.of(context);
    final open = ref.read(storiesItemLinksProvider).open;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (open != null)
            ListTile(
              key: const ValueKey('reviewRoleOpen'),
              minTileHeight: 56,
              leading: const Icon(Icons.open_in_new),
              title: Text(l10n.reviewRoleOpenFigure),
              onTap: () => Navigator.of(context).pop('open'),
            ),
          ListTile(
            key: const ValueKey('reviewRoleNotAFigure'),
            minTileHeight: 56,
            leading: const Icon(Icons.wallpaper),
            title: Text(l10n.notAFigure),
            onTap: () => Navigator.of(context).pop('notAFigure'),
          ),
        ]),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'open':
        await open!(context, ResourceRef(ResourceKind.figure, figure.id.value));
      case 'notAFigure':
        if (!await putFigureBack(context, ref, figure.id)) return;
    }
    // Renamed, put back or deleted on its page: read the figures again.
    if (mounted) await _load();
  }

  Future<void> _rename() async {
    final text = _title.text.trim();
    if (text.isEmpty) {
      _title.text = _c.story?.title ?? '';
      return;
    }
    await _c.rename(text);
  }

  Future<void> _play() async {
    final story = _c.story;
    if (story == null || _playing) return;
    _playing = true;
    try {
      await ref.read(storyStageProvider).playDraft(context, story);
    } finally {
      _playing = false;
    }
  }

  /// The stored stories made from [id].
  static Future<Set<StoryId>> _madeFrom(
          StoryLibrary library, StoryId id) async =>
      {
        for (final s in await library.stories())
          if (s.basedOn == id) s.id
      };

  /// Opens the draft (stored already) in the story editor; afterwards the review shows it as the
  /// editor left it.
  Future<void> _edit({LinePath? at}) async {
    final story = _c.story;
    if (story == null || _playing) return;
    _playing = true;
    try {
      await _rename();
      if (!mounted) return;
      final library = ref.read(storyLibraryProvider);
      final madeBefore = await _madeFrom(library, story.id);
      if (!mounted) return;
      await ref.read(storyEditingProvider).edit(context, story.id, at: at);
      // A story a newer app version wrote is saved as a new story based on it (ADR-0026): the
      // review goes on with that one.
      final copy = (await _madeFrom(library, story.id)).difference(madeBefore);
      final edited = await library.story(copy.firstOrNull ?? story.id);
      // Only a story the editor saved reloads: reloading clears the change round's inputs.
      if (edited != null &&
          (edited.id != story.id || edited.updatedAt != story.updatedAt) &&
          mounted) {
        await _c.open(edited);
      }
    } on Object {
      // The review keeps showing what it had.
    } finally {
      _playing = false;
    }
  }

  /// "Show where" for a change round the language check blocked (plan language-check): a story
  /// line opens in the editor at that line, the title and the change wishes are changed here.
  Future<void> _showWhere(MakerUnsuitableRequest problem) async {
    FocusScope.of(context).unfocus();
    final again = await resolveWritingRequest(
        context,
        ref,
        problem,
        WritingFixes(
          figureName: (id) => _figures[FigureId(id)]?.name,
          stageSetName: (id) => _sets[StageSetId(id)]?.title,
          story: _c.story,
          storyLine: (at) => _edit(at: at),
          renameStory: () async => _select(_title, _titleFocus, problem),
          changeRequest: (scene) async => _focusChange(scene, problem),
          afterFix: () async {
            _c.forgetRequest();
            await _load();
          },
        ));
    if (again && mounted) await _sendChanges();
  }

  /// Focuses [field] with the first flagged word selected.
  void _select(TextEditingController field, FocusNode? focus,
      MakerUnsuitableRequest problem) {
    final lower = field.text.toLowerCase();
    var selection = TextSelection.collapsed(offset: field.text.length);
    for (final f in problem.findings) {
      for (final word in f.words) {
        final at = lower.indexOf(word.toLowerCase());
        if (at >= 0) {
          selection =
              TextSelection(baseOffset: at, extentOffset: at + word.length);
          break;
        }
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      focus?.requestFocus();
      field.selection = selection;
    });
  }

  /// Focuses the change wish of [scene] (null: the whole story's).
  void _focusChange(String? scene, MakerUnsuitableRequest problem) {
    final focus =
        scene == null ? _wholeFocus : (_sceneFocus[scene] ??= FocusNode());
    _select(scene == null ? _whole : _fieldOf(scene), focus, problem);
  }

  /// "Show anyway" for a changed story the language check flagged: the parent gate, then the
  /// change is applied like any other.
  Future<void> _showAnyway() async {
    if (!await confirmShowAnyway(context) || !mounted) return;
    if (await _c.keepFlagged() && mounted) {
      _whole.clear();
      for (final c in _sceneFields.values) {
        c.clear();
      }
    }
  }

  Future<void> _sendChanges() async {
    if (!_c.hasChanges || _c.busy) return;
    FocusScope.of(context).unfocus();
    if (!await ensureAiSend(context,
            slot: AiModelSlot.story, maxCostUsd: _c.estimateChange) ||
        !mounted) {
      return;
    }
    if (await _c.sendChanges() && mounted) {
      _whole.clear();
      for (final c in _sceneFields.values) {
        c.clear();
      }
    }
  }

  Future<void> _done() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await _rename();
    if (await _c.done()) {
      messenger.showSnackBar(SnackBar(
          key: const ValueKey('reviewDoneNote'),
          content: Text(l10n.reviewDoneNote)));
      navigator.pop();
    }
  }

  Future<void> _writeAgain() async {
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => StoryMakerScreen(inputs: _c.inputs)));
  }

  Future<void> _newVersion() async {
    final navigator = Navigator.of(context);
    await _rename();
    final copy = await _c.newVersion();
    if (copy == null || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final controller = StoryMakerController(
      writer: container.read(writeStoryProvider),
      library: container.read(storyLibraryProvider),
      stageSets: container.read(stageSetLibraryProvider),
      inputs: _c.inputs,
    );
    unawaited(controller.open(copy));
    await navigator.pushReplacement(MaterialPageRoute<void>(
        builder: (_) => StoryReviewScreen(controller: controller)));
  }

  /// "Translate into …": a new story in the other language, based on this one (plan
  /// versions-and-translation); its review opens on top of this one.
  Future<void> _translate() async {
    await _rename();
    final story = _c.story;
    if (story == null || !mounted) return;
    await openTranslateStory(context, story);
  }

  Future<void> _throwAway() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('reviewThrowAwayDialog'),
        title: Text(l10n.reviewThrowAwayQuestion),
        actions: [
          TextButton(
            key: const ValueKey('reviewThrowAwayNo'),
            style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.no),
          ),
          FilledButton(
            key: const ValueKey('reviewThrowAwayYes'),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.yes),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    if (await _c.throwAway()) navigator.pop();
  }

  TextEditingController _fieldOf(String scene) => _sceneFields[scene] ??=
      TextEditingController(text: _c.sceneChange(scene));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final story = _c.story;
    if (story == null) {
      return Scaffold(
          appBar: AppBar(title: Text(l10n.storyReviewTitle)),
          body: const Center(child: CircularProgressIndicator()));
    }
    final script = switch (story.content) {
      ScriptedStory(:final script) => script,
    };
    final problem = _c.problem;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.storyReviewTitle),
        actions: [
          ScreenHint(id: 'storyReview', text: l10n.hintStoryReview),
          IconButton(
            key: const ValueKey('reviewReport'),
            tooltip: l10n.reportThis,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.flag_outlined),
            onPressed: () => reportStory(context, story),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.tonalIcon(
              key: const ValueKey('reviewDone'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _c.busy ? null : _done,
              icon: const Icon(Icons.check),
              label: Text(l10n.reviewDone),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(children: [
          ListView(
            key: const ValueKey('storyReview'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              writingColumn(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const ValueKey('reviewStoryTitle'),
                    controller: _title,
                    focusNode: _titleFocus,
                    maxLength: maxReviewTitleLength,
                    style: Theme.of(context).textTheme.headlineSmall,
                    decoration: InputDecoration(
                        labelText: l10n.reviewStoryTitle,
                        border: const OutlineInputBorder()),
                    onSubmitted: (_) => _rename(),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: StoryAudienceChip(story.audience,
                        key: const ValueKey('reviewAudience')),
                  ),
                  if (story.madeByNewerVersion)
                    // Plays as far as this version understands it (ADR-0026).
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        const Icon(Icons.info_outline),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(l10n.storyMadeByNewerVersion,
                              key: const ValueKey('reviewNewerVersion'),
                              style: Theme.of(context).textTheme.bodyMedium),
                        ),
                      ]),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const ValueKey('reviewPlay'),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 64),
                        textStyle: Theme.of(context).textTheme.titleLarge),
                    onPressed: _c.busy ? null : _play,
                    icon: const Icon(Icons.play_arrow, size: 36),
                    label: Text(l10n.reviewPlay),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey('reviewEdit'),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, writingButtonHeight)),
                    onPressed: _c.busy ? null : () => _edit(),
                    icon: const Icon(Icons.edit_note),
                    label: Text(l10n.editStory),
                  ),
                  if (problem != null) ...[
                    const SizedBox(height: 12),
                    WritingProblemCard(
                        problem: problem,
                        onRetry: _c.hasChanges ? _sendChanges : null,
                        onKeep: _c.keepWithoutLostLines,
                        onShowWhere: problem is MakerUnsuitableRequest
                            ? () => _showWhere(problem)
                            : null,
                        onShowAnyway: _showAnyway),
                  ],
                  for (final figure in _c.toAsk) _question(context, figure),
                  for (final name in _c.keptInBackground)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(l10n.reviewKeptNote(name),
                          key: ValueKey('reviewKept-$name'),
                          style: Theme.of(context).textTheme.bodySmall),
                    ),
                  if (script.cast.isNotEmpty) ...[
                    writingHeading(context, l10n.reviewCast),
                    Wrap(
                      key: const ValueKey('reviewCast'),
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final member in script.cast)
                          // A tap: the figure's page, or "Not a figure" (plan
                          // item-pages-and-links); a role whose figure is gone only shows.
                          ActionChip(
                            key: ValueKey('reviewRole-${member.id.value}'),
                            avatar: SizedBox.square(
                                dimension: 28,
                                child: FigureSprite(
                                    figure: FigureId(member.figure.id))),
                            label: Text(member.name),
                            onPressed: _cutOut(member.figure.id) == null
                                ? null
                                : () => _roleActions(member),
                          ),
                      ],
                    ),
                    // The draft is the writer's answer and is kept (Decision 9): a role
                    // whose figure is gone is named, with the way to a story without it.
                    for (final member in script.cast)
                      if (_figuresRead &&
                          !_figures.containsKey(FigureId(member.figure.id)))
                        Padding(
                          key: ValueKey(
                              'reviewRoleNoPicture-${member.id.value}'),
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(l10n.reviewRoleNoPicture(member.name)),
                              OutlinedButton.icon(
                                key: ValueKey(
                                    'reviewRoleWriteAgain-${member.id.value}'),
                                style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 48)),
                                onPressed: _c.busy ? null : _writeAgain,
                                icon: const Icon(Icons.refresh),
                                label: Text(l10n.reviewWriteAgain),
                              ),
                            ],
                          ),
                        ),
                    // "Everyone plays" (ADR-0035): the story is kept as written; a figure
                    // the family asked for that is in no scene is named, with the way to a
                    // new try.
                    if (_request case final request?)
                      for (final figure in WriteStory.missingIn(story, request))
                        Padding(
                          key: ValueKey(
                              'reviewEveryoneMissing-${figure.ref.id}'),
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                SizedBox.square(
                                    dimension: 28,
                                    child: FigureSprite(
                                        figure: FigureId(figure.ref.id))),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(l10n.reviewEveryoneMissing(
                                      figure.facts?.name ??
                                          l10n.reviewBackgroundUnnamed)),
                                ),
                              ]),
                              OutlinedButton.icon(
                                key: ValueKey(
                                    'reviewEveryoneWriteAgain-${figure.ref.id}'),
                                style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 48)),
                                onPressed: _c.busy ? null : _writeAgain,
                                icon: const Icon(Icons.refresh),
                                label: Text(l10n.reviewWriteAgain),
                              ),
                            ],
                          ),
                        ),
                  ],
                  // What it was made from, as links to those things' pages (plan
                  // item-pages-and-links): the review is a draft's page.
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: StoryMadeFrom(story: story),
                  ),
                  if (_c.outline.isNotEmpty) ...[
                    writingHeading(context, l10n.reviewOutline),
                    for (final (i, entry) in _c.outline.indexed)
                      Padding(
                        key: ValueKey('reviewOutline-${entry.scene}'),
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('${i + 1}. ${entry.summary}'),
                      ),
                  ],
                  for (final (i, scene) in script.scenes.indexed)
                    _sceneCard(context, script, scene, i + 1),
                  ..._changeSection(context, story),
                  ..._moreSection(context),
                ],
              )),
            ],
          ),
          if (_c.busy)
            // A change of the story shows the title it has; one of the staging only the
            // message, as before.
            PlaybillCover(
                playbill: Playbill.changing(
                    title: _c.changingStory ? story.title : null,
                    message: l10n.reviewChanging),
                onStop: _c.cancel),
        ]),
      ),
    );
  }

  Widget _question(BuildContext context, BackgroundFigure figure) {
    final l10n = AppLocalizations.of(context);
    final request = _request;
    final name =
        (request == null ? null : backgroundFigureName(figure, request)) ??
            _figures[FigureId(figure.figure.id)]?.name;
    final shown = name ?? l10n.reviewBackgroundUnnamed;
    final key = '${figure.screen.value}-${figure.placed.value}';
    return Card(
      key: ValueKey('reviewQuestion-$key'),
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              SizedBox.square(
                  dimension: 48,
                  child: FigureSprite(figure: FigureId(figure.figure.id))),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(l10n.reviewBackgroundQuestion(shown),
                      style: Theme.of(context).textTheme.titleMedium)),
            ]),
            const SizedBox(height: 4),
            Text(l10n.reviewBackgroundUsedElsewhere,
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 8, children: [
              FilledButton(
                key: ValueKey('reviewTakeOut-$key'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () =>
                    _c.answerBackground(figure, takeOut: true, name: shown),
                child: Text(l10n.reviewTakeOut),
              ),
              OutlinedButton(
                key: ValueKey('reviewKeepIn-$key'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () =>
                    _c.answerBackground(figure, takeOut: false, name: shown),
                child: Text(l10n.reviewKeepIn),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _sceneCard(
      BuildContext context, StoryScript script, Scene scene, int number) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final screen = switch (scene.backdrop) {
      ScreenBackdrop(:final screen) => screenOfRef(screen),
      _ => null,
    };
    final set = screen == null ? null : _sets[screen.set];
    final stageScreen =
        set?.screens.where((s) => s.id == screen!.screen).firstOrNull;
    final field = _fieldOf(scene.id);
    return Card(
      key: ValueKey('reviewScene-${scene.id}'),
      margin: const EdgeInsets.only(top: 16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 120,
                child: AspectRatio(
                  aspectRatio: StageFrame.aspectRatio,
                  child: stageScreen != null
                      ? StageSetCanvas(screen: stageScreen, figures: _figures)
                      : DecoratedBox(
                          decoration: BoxDecoration(
                              color: const Color(0xFFFFF8E7),
                              border: Border.all(color: theme.dividerColor)),
                          child: Center(
                              child: Text(l10n.reviewOnPaper,
                                  style: theme.textTheme.bodySmall)),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.reviewScene(number),
                          style: theme.textTheme.titleMedium),
                      if (set != null)
                        Text(set.title ?? l10n.stageSetUnnamed,
                            style: theme.textTheme.bodySmall),
                    ]),
              ),
            ]),
            const SizedBox(height: 8),
            for (final line in linesOf(scene))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text.rich(TextSpan(children: [
                  TextSpan(
                      text:
                          '${speakerName(line, script) ?? l10n.reviewNarrator}: ',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  TextSpan(text: line.text),
                ])),
              ),
            if (scene.stageWish case final wish? when wish.trim().isNotEmpty)
              Text(wish,
                  key: ValueKey('reviewStageWish-${scene.id}'),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(fontStyle: FontStyle.italic)),
            if (_c.canChange) ...[
              const SizedBox(height: 8),
              TextField(
                key: ValueKey('reviewSceneChange-${scene.id}'),
                controller: field,
                focusNode: _sceneFocus[scene.id] ??= FocusNode(),
                minLines: 1,
                maxLines: 4,
                maxLength: maxMakerLineLength,
                decoration: InputDecoration(
                  labelText: l10n.reviewSceneChange,
                  border: const OutlineInputBorder(),
                  counterText: '',
                ),
                onChanged: (text) => _c.setSceneChange(scene.id, text),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _changeSection(BuildContext context, Story story) {
    final l10n = AppLocalizations.of(context);
    if (!_c.canChange) {
      return [
        const SizedBox(height: 16),
        Text(l10n.reviewNoChangeRound,
            key: const ValueKey('reviewNoChangeRound')),
      ];
    }
    return [
      const SizedBox(height: 16),
      TextField(
        key: const ValueKey('reviewWholeChange'),
        controller: _whole,
        focusNode: _wholeFocus,
        minLines: 1,
        maxLines: 4,
        maxLength: maxMakerLineLength,
        decoration: InputDecoration(
          labelText: l10n.reviewWholeChange,
          border: const OutlineInputBorder(),
          counterText: '',
        ),
        onChanged: _c.setWholeChange,
      ),
      const SizedBox(height: 12),
      storySendNotice(
          _c.estimateChange, (story.id, story.updatedAt, _c.hasChanges)),
      const SizedBox(height: 8),
      FilledButton.icon(
        key: const ValueKey('reviewSendChanges'),
        style: FilledButton.styleFrom(
            minimumSize: const Size(0, writingButtonHeight)),
        onPressed: _c.hasChanges && !_c.busy ? _sendChanges : null,
        icon: const Icon(Icons.edit_note),
        label: Text(l10n.reviewSendChanges),
      ),
    ];
  }

  List<Widget> _moreSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return [
      const SizedBox(height: 24),
      const Divider(),
      Wrap(spacing: 12, runSpacing: 8, children: [
        OutlinedButton.icon(
          key: const ValueKey('reviewWriteAgain'),
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, writingButtonHeight)),
          onPressed: _c.busy ? null : _writeAgain,
          icon: const Icon(Icons.refresh),
          label: Text(l10n.reviewWriteAgain),
        ),
        OutlinedButton.icon(
          key: const ValueKey('reviewNewVersion'),
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, writingButtonHeight)),
          onPressed: _c.busy ? null : _newVersion,
          icon: const Icon(Icons.call_split),
          label: Text(l10n.makeNewFromStory),
        ),
        if (_c.story case final story?)
          OutlinedButton.icon(
            key: const ValueKey('reviewTranslate'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, writingButtonHeight)),
            onPressed: _c.busy ? null : _translate,
            icon: const Icon(Icons.translate),
            label: Text(translateLabel(l10n, story.language)),
          ),
        if (_c.story?.marks.contains(SystemMark.draft) ?? false)
          TextButton.icon(
            key: const ValueKey('reviewThrowAway'),
            style: TextButton.styleFrom(
                minimumSize: const Size(0, writingButtonHeight)),
            onPressed: _c.busy ? null : _throwAway,
            icon: const Icon(Icons.delete_outline),
            label: Text(l10n.reviewThrowAway),
          ),
      ]),
    ];
  }
}
