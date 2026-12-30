// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show DictationButton, ScreenHint, dictationLanguageFor;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show ResourceFields, ResourceQuery, applyQuery;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/full_sheet.dart';
import '../../library/library.dart';
import '../../playwright/playwright.dart'
    show CraftCard, craftDeckProvider, surpriseIdea;
import '../../script/script.dart';
import '../../stage_sets/stage_sets.dart';
import '../../writing/writing.dart';
import 'library_trip.dart';
import 'maker_providers.dart';
import 'playbill.dart';
import 'story_maker_controller.dart';
import 'story_review_screen.dart';
import 'unsuitable_places.dart';
import 'writing_widgets.dart';

/// "Make a story" (plan prompt-screen, Decision 3): the picked stage sets and figures as chips
/// (more from the library's choosers), the wish (an idea, typed or said through `audio`'s
/// [DictationButton], or "My own lines"), tone, genre and, without a prompt, a story idea
/// ("Surprise me" picks one), the story's language, the send notice and "Write the story".
/// The switch "The AI may add more from the library" (plan story-types-b-c) lets the writer take
/// candidates from the library too; "Get more from the library" opens the library through the
/// [VisitLibrary] door and comes back here with what was added ("New" in the choosers).
/// Writing asks first whether the inputs fit, then for consent and the cost gate
/// ([ensureAiSend]); while the writer works a cover offers "Stop waiting"; a written story is
/// stored as a draft and the review replaces this screen.
class StoryMakerScreen extends ConsumerStatefulWidget {
  const StoryMakerScreen({super.key, required this.inputs, this.random});

  final MakerInputs inputs;

  /// For "Surprise me" (tests pass a seeded one).
  final Random? random;

  @override
  ConsumerState<StoryMakerScreen> createState() => _StoryMakerScreenState();
}

class _StoryMakerScreenState extends ConsumerState<StoryMakerScreen> {
  late final StoryMakerController _c = StoryMakerController(
    writer: ref.read(writeStoryProvider),
    library: ref.read(storyLibraryProvider),
    stageSets: ref.read(stageSetLibraryProvider),
    inputs: widget.inputs,
  );
  late final _prompt = TextEditingController(text: widget.inputs.prompt);
  late final _lines = TextEditingController(text: widget.inputs.ownLines);
  final _promptFocus = FocusNode();
  final _linesFocus = FocusNode();
  late final Random _random = widget.random ?? Random();
  // The review took the session over.
  var _handedOver = false;
  Map<StageSetId, StageSet> _sets = const {};
  Map<FigureId, Figure> _figures = const {};

  // What was made during trips into the library: first and marked "New" in the choosers.
  final _newSets = <StageSetId>{};
  final _newFigures = <FigureId>{};

  // What the send notice estimates; changes a moment after typing stops.
  var _noticeKey = 0;
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _c.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _c.removeListener(_changed);
    if (!_handedOver) _c.dispose();
    _prompt.dispose();
    _lines.dispose();
    _promptFocus.dispose();
    _linesFocus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final sets = await ref.read(stageSetLibraryProvider).stageSets();
      final figures = await ref.read(figureCatalogProvider).figures();
      if (!mounted) return;
      setState(() {
        _sets = {for (final s in sets) s.id: s};
        _figures = {for (final f in figures) f.id: f};
      });
    } on Object {
      // The chips show what they can; the choosers say there is nothing.
    }
  }

  void _update(MakerInputs inputs, {bool typed = false}) {
    _c.update(inputs);
    _typing?.cancel();
    if (typed) {
      _typing = Timer(const Duration(milliseconds: 700), () {
        if (mounted) setState(() => _noticeKey++);
      });
    } else {
      setState(() => _noticeKey++);
    }
  }

  Future<void> _write() async {
    if (!canWrite(_c.inputs) || _c.busy) return;
    FocusScope.of(context).unfocus();
    if (!await _c.fits() || !mounted) return;
    if (!await ensureAiSend(context,
            slot: AiModelSlot.story, maxCostUsd: _c.estimateWrite) ||
        !mounted) {
      return;
    }
    if (!await _c.write() || !mounted) return;
    _handedOver = true;
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => StoryReviewScreen(controller: _c)));
  }

  Future<void> _keepWithoutLostLines() async {
    final navigator = Navigator.of(context);
    if (!await _c.keepWithoutLostLines() || !mounted) return;
    _handedOver = true;
    await navigator.pushReplacement(MaterialPageRoute<void>(
        builder: (_) => StoryReviewScreen(controller: _c)));
  }

  /// "Show where" for a request the language check blocked (plan language-check): the places
  /// with their fixes; the idea and the own lines are changed here, a figure on its sheet, a
  /// stage set in its editor. Sent again when every word was marked as fine.
  Future<void> _showWhere(MakerUnsuitableRequest problem) async {
    FocusScope.of(context).unfocus();
    final again = await resolveWritingRequest(
        context,
        ref,
        problem,
        WritingFixes(
          figureName: (id) => _figures[FigureId(id)]?.name,
          stageSetName: (id) => _sets[StageSetId(id)]?.title,
          changeIdea: () async => _focusText(
              ownLines: false,
              words: [for (final f in problem.findings) ...f.words]),
          changeOwnLine: (line) async => _focusText(ownLines: true, line: line),
          removeOwnLine: (line) async => _removeOwnLine(line),
          afterFix: () async {
            _c.forgetRequest();
            await _load();
            if (mounted) setState(() => _noticeKey++);
          },
        ));
    if (again && mounted) {
      _c.forgetRequest();
      await _write();
    }
  }

  /// Shows the idea (or the own lines) field focused, with the first flagged [words] (or own line
  /// [line]) selected.
  void _focusText(
      {required bool ownLines, List<String> words = const [], int? line}) {
    if (!mounted) return;
    if (_c.inputs.ownLinesMode != ownLines) {
      _update(_c.inputs.copyWith(ownLinesMode: ownLines));
    }
    final controller = ownLines ? _lines : _prompt;
    final text = controller.text;
    var selection = TextSelection.collapsed(offset: text.length);
    if (line != null) {
      final span = _ownLineSpan(text, line);
      if (span != null) {
        selection = TextSelection(baseOffset: span.$1, extentOffset: span.$2);
      }
    } else {
      final lower = text.toLowerCase();
      for (final word in words) {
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
      (ownLines ? _linesFocus : _promptFocus).requestFocus();
      controller.selection = selection;
    });
  }

  /// Removes own line [line] (counted as the request counts them: non-empty lines).
  void _removeOwnLine(int line) {
    final text = _lines.text;
    final span = _ownLineSpan(text, line);
    if (span == null) return;
    final before = text.substring(0, span.$1);
    var after = text.substring(span.$2);
    if (after.startsWith('\n')) after = after.substring(1);
    final joined = '$before$after';
    _lines.text = joined;
    _update(_c.inputs.copyWith(ownLines: joined));
  }

  /// Where own line [line] (the request's numbering: non-empty lines, 0 first) is in [text].
  static (int, int)? _ownLineSpan(String text, int line) {
    var offset = 0, index = 0;
    for (final raw in text.split('\n')) {
      if (raw.trim().isNotEmpty) {
        if (index == line) return (offset, offset + raw.length);
        index++;
      }
      offset += raw.length + 1;
    }
    return null;
  }

  /// "Show anyway" for a story the language check flagged: the parent gate, then it is kept and
  /// reviewed like any other.
  Future<void> _showAnyway() async {
    final navigator = Navigator.of(context);
    if (!await confirmShowAnyway(context) || !mounted) return;
    if (!await _c.keepFlagged() || !mounted) return;
    _handedOver = true;
    await navigator.pushReplacement(MaterialPageRoute<void>(
        builder: (_) => StoryReviewScreen(controller: _c)));
  }

  void _setWithLibrary(bool on) {
    _update(_c.inputs.copyWith(withLibrary: on));
    unawaited(ref
        .read(createStoryChoicesProvider)
        .rememberWithLibrary(_c.inputs.making, on));
  }

  void _setEveryonePlays(bool on) {
    _update(_c.inputs.copyWith(everyonePlays: on));
    unawaited(ref
        .read(createStoryChoicesProvider)
        .rememberEveryonePlays(_c.inputs.making, on));
  }

  /// "Get more from the library" (plan story-types-b-c, Decision 10): the library in its trip
  /// form; back here, what was added joins the picks, the library is read again and what was
  /// made meanwhile is marked new. Everything typed and picked stays.
  Future<void> _visitLibrary() async {
    final visit = ref.read(visitLibraryProvider);
    if (visit == null) return;
    FocusScope.of(context).unfocus();
    final sets = {..._sets.keys};
    final figures = {..._figures.keys};
    final LibraryTrip trip;
    try {
      trip = await visit(context);
    } on Object {
      return;
    }
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    final inputs = _c.inputs;
    setState(() {
      _newSets.addAll(_sets.keys.where((id) => !sets.contains(id)));
      _newFigures.addAll(_figures.keys.where((id) => !figures.contains(id)));
    });
    _update(inputs.copyWith(
      stageSets: {
        ...inputs.stageSets,
        for (final id in trip.stageSets)
          if (_sets.containsKey(id)) id,
      }.toList(),
      figures: {
        ...inputs.figures,
        for (final id in trip.figures)
          if (_figures.containsKey(id)) FigureRef(id.value),
      }.toList(),
    ));
  }

  /// The chooser's way into the library when it is empty: closes the chooser, then the trip.
  VoidCallback? _visitFromChooser(BuildContext sheet) =>
      ref.read(visitLibraryProvider) == null
          ? null
          : () {
              Navigator.of(sheet).pop();
              unawaited(_visitLibrary());
            };

  Future<void> _addStageSet() async {
    final l10n = AppLocalizations.of(context);
    final sets = [
      for (final s in _sets.values)
        if (!_c.inputs.stageSets.contains(s.id)) s
    ]..sort((a, b) =>
        (_newSets.contains(a.id) ? 0 : 1) - (_newSets.contains(b.id) ? 0 : 1));
    final picked = await showFullSheet<StageSetId>(
      context,
      closeKey: 'makerChooserClose',
      builder: (context) => _StageSetChooser(
          sets: sets,
          figures: _figures,
          isNew: _newSets,
          onVisitLibrary: _visitFromChooser(context),
          title: l10n.makerChooseStageSet),
    );
    if (picked == null || !mounted) return;
    _update(_c.inputs.copyWith(stageSets: [..._c.inputs.stageSets, picked]));
  }

  Future<void> _addFigures() async {
    final l10n = AppLocalizations.of(context);
    final figures = [
      for (final f in _figures.values)
        if (!f.isPlate && !_c.inputs.figures.contains(_refOf(f))) f
    ]..sort((a, b) =>
        (_newFigures.contains(a.id) ? 0 : 1) -
        (_newFigures.contains(b.id) ? 0 : 1));
    final picked = await showFullSheet<List<FigureId>>(
      context,
      closeKey: 'makerChooserClose',
      builder: (context) => _FigureChooser(
          figures: figures,
          isNew: _newFigures,
          onVisitLibrary: _visitFromChooser(context),
          title: l10n.makerChooseFigures),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    _update(_c.inputs.copyWith(figures: [
      ..._c.inputs.figures,
      for (final id in picked) FigureRef(id.value),
    ]));
  }

  static FigureRef _refOf(Figure f) => FigureRef(f.id.value);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final problem = _c.problem;
    return Scaffold(
      appBar: AppBar(
          title: Text(l10n.makeStory),
          actions: [ScreenHint(id: 'maker', text: l10n.hintMaker)]),
      body: SafeArea(
        child: Stack(children: [
          ListView(
            key: const ValueKey('storyMaker'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              writingColumn(Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ..._inputsSection(context),
                  ..._wishSection(context),
                  ..._modifierSections(context),
                  ..._languageSection(context),
                  const SizedBox(height: 24),
                  if (problem != null) ...[
                    WritingProblemCard(
                        problem: problem,
                        onRetry: _write,
                        onKeep: _keepWithoutLostLines,
                        onShowWhere: problem is MakerUnsuitableRequest
                            ? () => _showWhere(problem)
                            : null,
                        onShowAnyway: _showAnyway),
                    const SizedBox(height: 12),
                  ],
                  storySendNotice(_c.estimateWrite, _noticeKey),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const ValueKey('makerWrite'),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 64),
                        textStyle: Theme.of(context).textTheme.titleLarge),
                    onPressed: canWrite(_c.inputs) && !_c.busy ? _write : null,
                    icon: const Icon(Icons.auto_stories, size: 32),
                    label: Text(l10n.makerWrite),
                  ),
                ],
              )),
            ],
          ),
          if (_c.busy)
            PlaybillCover(
                playbill: Playbill(
                    steps: _c.writeSteps,
                    brief: _c.playbill,
                    message: l10n.makerWriting),
                onStop: _c.cancel),
        ]),
      ),
    );
  }

  List<Widget> _inputsSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inputs = _c.inputs;
    final nothing = inputs.stageSets.isEmpty && inputs.figures.isEmpty;
    return [
      writingHeading(context, l10n.makerWho),
      Wrap(
        key: const ValueKey('makerPicked'),
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final id in inputs.stageSets)
            InputChip(
              key: ValueKey('makerStageSet-${id.value}'),
              avatar: const Icon(Icons.landscape),
              label: Text(_sets[id]?.title ?? l10n.stageSetUnnamed),
              deleteButtonTooltipMessage: l10n.makerRemove,
              onDeleted: () => _update(inputs.copyWith(
                  stageSets: [...inputs.stageSets]..remove(id))),
            ),
          for (final ref in inputs.figures)
            InputChip(
              key: ValueKey('makerFigure-${ref.id}'),
              avatar: SizedBox.square(
                  dimension: 24, child: FigureSprite(figure: FigureId(ref.id))),
              label: Text(_figures[FigureId(ref.id)]?.name ?? '…'),
              deleteButtonTooltipMessage: l10n.makerRemove,
              onDeleted: () => _update(
                  inputs.copyWith(figures: [...inputs.figures]..remove(ref))),
            ),
        ],
      ),
      if (nothing)
        Text(l10n.makerNothingPicked,
            key: const ValueKey('makerNothingPicked'),
            style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: 8),
      Wrap(spacing: 12, runSpacing: 8, children: [
        if (ref.watch(visitLibraryProvider) != null)
          OutlinedButton.icon(
            key: const ValueKey('makerVisitLibrary'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, writingButtonHeight)),
            onPressed: _visitLibrary,
            icon: const Icon(Icons.travel_explore),
            label: Text(l10n.makerVisitLibrary),
          ),
        OutlinedButton.icon(
          key: const ValueKey('makerAddStageSet'),
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, writingButtonHeight)),
          onPressed: _addStageSet,
          icon: const Icon(Icons.landscape),
          label: Text(l10n.makerAddStageSet),
        ),
        OutlinedButton.icon(
          key: const ValueKey('makerAddFigures'),
          style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, writingButtonHeight)),
          onPressed: _addFigures,
          icon: const Icon(Icons.emoji_people),
          label: Text(l10n.makerAddFigures),
        ),
      ]),
      if (inputs.making.hasLibrarySwitch) ...[
        const SizedBox(height: 8),
        withLibrarySwitch(context,
            key: 'makerWithLibrary',
            value: inputs.withLibrary,
            onChanged: _setWithLibrary),
      ],
      // "Everyone plays" (ADR-0035): every picked figure that can act or move must be on
      // stage; off in the builder unless the family left it on.
      everyonePlaysSwitch(context,
          key: 'makerEveryonePlays',
          value: inputs.everyonePlays,
          onChanged: _setEveryonePlays),
    ];
  }

  List<Widget> _wishSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inputs = _c.inputs;
    final ownLines = inputs.ownLinesMode;
    final controller = ownLines ? _lines : _prompt;
    void append(String said) {
      final text = controller.text.trimRight();
      var joined = text.isEmpty
          ? said
          : ownLines
              ? '$text\n$said'
              : '$text $said';
      // Said text skips the field's length cap: the prompt keeps to it here.
      if (!ownLines && joined.runes.length > maxMakerPromptLength) {
        joined = String.fromCharCodes(joined.runes.take(maxMakerPromptLength));
      }
      controller.text = joined;
      controller.selection = TextSelection.collapsed(offset: joined.length);
      _update(ownLines
          ? inputs.copyWith(ownLines: joined)
          : inputs.copyWith(prompt: joined));
    }

    return [
      const SizedBox(height: 16),
      SegmentedButton<bool>(
        key: const ValueKey('makerMode'),
        segments: [
          ButtonSegment(
              value: false,
              icon: const Icon(Icons.lightbulb_outline),
              label: Text(l10n.makerModeIdea,
                  key: const ValueKey('makerModeIdea'))),
          ButtonSegment(
              value: true,
              icon: const Icon(Icons.format_quote),
              label: Text(l10n.makerModeOwnLines,
                  key: const ValueKey('makerModeOwnLines'))),
        ],
        selected: {ownLines},
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
            minimumSize: const Size(0, writingButtonHeight)),
        onSelectionChanged: (s) =>
            _update(inputs.copyWith(ownLinesMode: s.first)),
      ),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ownLines
                ? TextField(
                    key: const ValueKey('makerOwnLines'),
                    controller: _lines,
                    focusNode: _linesFocus,
                    minLines: 4,
                    maxLines: 10,
                    maxLength: maxMakerOwnLines * (maxMakerLineLength + 1),
                    decoration: InputDecoration(
                      labelText: l10n.makerOwnLinesLabel,
                      helperText: l10n.makerOwnLinesHelp,
                      errorText: withinMakerLimits(inputs)
                          ? null
                          : l10n.makerOwnLinesTooMuch(
                              maxMakerOwnLines, maxMakerLineLength),
                      errorMaxLines: 3,
                      helperMaxLines: 3,
                      border: const OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                    onChanged: (text) =>
                        _update(inputs.copyWith(ownLines: text), typed: true),
                  )
                : TextField(
                    key: const ValueKey('makerPrompt'),
                    controller: _prompt,
                    focusNode: _promptFocus,
                    minLines: 2,
                    maxLines: 6,
                    maxLength: maxMakerPromptLength,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: l10n.makerPromptLabel,
                      hintText: l10n.makerPromptHint,
                      border: const OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                    onChanged: (text) =>
                        _update(inputs.copyWith(prompt: text), typed: true),
                  ),
          ),
          const SizedBox(width: 12),
          DictationButton(
            language: _dictationLanguage(inputs.language),
            onText: append,
          ),
        ],
      ),
    ];
  }

  /// The story's language decides what the microphone listens for.
  static String _dictationLanguage(String language) =>
      dictationLanguageFor(language);

  List<Widget> _modifierSections(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inputs = _c.inputs;
    final appLanguage = Localizations.localeOf(context).languageCode;
    // The craft cards (the part `playwright`'s): the chips in the card file's order. While
    // the file is read a wheel stands in their place; a file that can't be read leaves the
    // chips away (and a write fails, as the writer has no cards either).
    final cards = ref.watch(craftDeckProvider);
    final deck = cards.value;
    if (deck == null) {
      return [
        if (cards.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child:
                  CircularProgressIndicator(key: ValueKey('makerCardsLoading')),
            ),
          ),
      ];
    }
    Widget chips(String kind, List<CraftCard> list, String? picked,
            void Function(String? id) pick) =>
        Wrap(
          key: ValueKey('makerChips-$kind'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in list)
              ChoiceChip(
                key: ValueKey('maker-$kind-${m.id}'),
                label: Text(m.label(appLanguage)),
                selected: picked == m.id,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (on) => pick(on ? m.id : null),
              ),
          ],
        );
    return [
      writingHeading(context, l10n.makerTone),
      chips('tone', deck.tones, inputs.tone,
          (id) => _update(inputs.copyWith(tone: () => id))),
      writingHeading(context, l10n.makerGenre),
      chips('genre', deck.genres, inputs.genre,
          (id) => _update(inputs.copyWith(genre: () => id))),
      if (inputs.seedAllowed) ...[
        writingHeading(context, l10n.makerSeed),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const ValueKey('makerSurprise'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, writingButtonHeight)),
            onPressed: () => _update(inputs.copyWith(
                seed: () => surpriseIdea(deck, inputs.seed, _random.nextInt))),
            icon: const Icon(Icons.casino),
            label: Text(l10n.makerSurprise),
          ),
        ),
        const SizedBox(height: 8),
        chips('seed', deck.ideas, inputs.seed,
            (id) => _update(inputs.copyWith(seed: () => id))),
      ],
    ];
  }

  List<Widget> _languageSection(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inputs = _c.inputs;
    return [
      writingHeading(context, l10n.makerLanguage),
      SegmentedButton<String>(
        key: const ValueKey('makerLanguage'),
        segments: [
          ButtonSegment(
              value: 'de',
              label: Text(l10n.storyLanguageGerman,
                  key: const ValueKey('makerLanguage-de'))),
          ButtonSegment(
              value: 'en',
              label: Text(l10n.storyLanguageEnglish,
                  key: const ValueKey('makerLanguage-en'))),
        ],
        selected: {inputs.language},
        style: SegmentedButton.styleFrom(
            minimumSize: const Size(0, writingButtonHeight)),
        onSelectionChanged: (s) => _update(inputs.copyWith(language: s.first)),
      ),
    ];
  }
}

/// [rows] as a chooser shows them: what [query] leaves of them in its order ([fields]: the
/// search and the sort of the library's tab), those made during a trip ([isNew]) first.
List<T> _chosenOrder<T>(List<T> rows, ResourceFields<T> fields,
    ResourceQuery query, bool Function(T row) isNew) {
  final left = [for (final g in applyQuery(rows, fields, query)) ...g.items];
  return [...left.where(isNew), ...left.where((row) => !isNew(row))];
}

/// Picks one stage set (its first scene's look and its title), with the library's search
/// field and sort button (plan library-filter-sort).
class _StageSetChooser extends StatefulWidget {
  const _StageSetChooser(
      {required this.sets,
      required this.figures,
      required this.title,
      this.isNew = const {},
      this.onVisitLibrary});

  final List<StageSet> sets;
  final Map<FigureId, Figure> figures;
  final String title;

  /// Made during a trip into the library: marked "New".
  final Set<StageSetId> isNew;

  /// "Get more from the library" in the empty state; null without the door.
  final VoidCallback? onVisitLibrary;

  @override
  State<_StageSetChooser> createState() => _StageSetChooserState();
}

class _StageSetChooserState extends State<_StageSetChooser> {
  static final _fields = stageSetFields().searchAndSort();
  var _query = const ResourceQuery();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final figures = widget.figures;
    final rows = stageSetListingsOf(widget.sets, figures, const {});
    final labels = stageSetFindLabels(l10n);
    final sets = [
      for (final row in _chosenOrder(
          rows, _fields, _query, (row) => widget.isNew.contains(row.set.id)))
        row.set,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child:
              Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (widget.sets.isEmpty)
          _EmptyChooser(
              textKey: 'makerNoStageSets',
              text: l10n.makerNoStageSets,
              onVisitLibrary: widget.onVisitLibrary)
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: LibraryFindBar<StageSetListing>(
                items: rows,
                fields: _fields,
                query: _query,
                onQuery: (q) => setState(() => _query = q),
                labels: labels),
          ),
          if (sets.isEmpty)
            nothingFoundOf(context, rows, _fields, _query, labels,
                onQuery: (q) => setState(() => _query = q)),
          Flexible(
            child: GridView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.all(12),
              gridDelegate:
                  libraryGridOf(context, extent: 280, childAspectRatio: 1.3),
              itemCount: sets.length,
              itemBuilder: (context, i) => Card(
                key: ValueKey('makerChooseStageSet-${sets[i].id.value}'),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(sets[i].id),
                  child: Column(children: [
                    Expanded(
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: StageFrame.aspectRatio,
                          child: StageSetCanvas(
                              screen: sets[i].screens.first, figures: figures),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(children: [
                        if (widget.isNew.contains(sets[i].id)) ...[
                          _NewMark(id: 'makerNewStageSet-${sets[i].id.value}'),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(sets[i].title ?? l10n.stageSetUnnamed,
                              overflow: TextOverflow.ellipsis),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Picks figures (several; "Done" closes with them), with the library's search field and sort
/// button (plan library-filter-sort).
class _FigureChooser extends StatefulWidget {
  const _FigureChooser(
      {required this.figures,
      required this.title,
      this.isNew = const {},
      this.onVisitLibrary});

  final List<Figure> figures;
  final String title;

  /// Made during a trip into the library: marked "New".
  final Set<FigureId> isNew;

  /// "Get more from the library" in the empty state; null without the door.
  final VoidCallback? onVisitLibrary;

  @override
  State<_FigureChooser> createState() => _FigureChooserState();
}

class _FigureChooserState extends State<_FigureChooser> {
  static final _fields = figureFields().searchAndSort();
  final _picked = <FigureId>[];
  var _query = const ResourceQuery();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final rows = [for (final f in widget.figures) FigureListing(f)];
    final labels = figureFindLabels(l10n);
    final figures = [
      for (final row in _chosenOrder(
          rows, _fields, _query, (row) => widget.isNew.contains(row.figure.id)))
        row.figure,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(children: [
            Expanded(
                child: Text(widget.title,
                    style: Theme.of(context).textTheme.titleLarge)),
            FilledButton(
              key: const ValueKey('makerChooseDone'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => Navigator.of(context).pop([..._picked]),
              child: Text(l10n.makerChooseDone),
            ),
          ]),
        ),
        if (widget.figures.isEmpty)
          _EmptyChooser(
              textKey: 'makerNoFigures',
              text: l10n.makerNoFigures,
              onVisitLibrary: widget.onVisitLibrary)
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: LibraryFindBar<FigureListing>(
                items: rows,
                fields: _fields,
                query: _query,
                onQuery: (q) => setState(() => _query = q),
                labels: labels),
          ),
          if (figures.isEmpty)
            nothingFoundOf(context, rows, _fields, _query, labels,
                onQuery: (q) => setState(() => _query = q)),
          Flexible(
            child: GridView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.all(12),
              gridDelegate: libraryGridOf(context),
              itemCount: figures.length,
              itemBuilder: (context, i) {
                final figure = figures[i];
                final on = _picked.contains(figure.id);
                return Card(
                  key: ValueKey('makerChooseFigure-${figure.id.value}'),
                  clipBehavior: Clip.antiAlias,
                  shape: on
                      ? RoundedRectangleBorder(
                          side: BorderSide(color: colors.primary, width: 4),
                          borderRadius: BorderRadius.circular(12))
                      : null,
                  child: InkWell(
                    onTap: () => setState(() => on
                        ? _picked.remove(figure.id)
                        : _picked.add(figure.id)),
                    child: Stack(children: [
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 32),
                          child: FigureSprite(figure: figure.id),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 6,
                        child: Text(figure.name ?? '…',
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis),
                      ),
                      if (widget.isNew.contains(figure.id))
                        Positioned(
                          top: 6,
                          left: 6,
                          child:
                              _NewMark(id: 'makerNewFigure-${figure.id.value}'),
                        ),
                      if (on)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Icon(Icons.check_circle,
                              color: colors.primary, size: 32),
                        ),
                    ]),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// A chooser with nothing to choose: says so and, with the door, offers the library.
class _EmptyChooser extends StatelessWidget {
  const _EmptyChooser(
      {required this.textKey, required this.text, this.onVisitLibrary});

  final String textKey;
  final String text;
  final VoidCallback? onVisitLibrary;

  @override
  Widget build(BuildContext context) {
    final visit = onVisitLibrary;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, key: ValueKey(textKey)),
          if (visit != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const ValueKey('makerChooserVisitLibrary'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, writingButtonHeight)),
              onPressed: visit,
              icon: const Icon(Icons.travel_explore),
              label: Text(AppLocalizations.of(context).makerVisitLibrary),
            ),
          ],
        ],
      ),
    );
  }
}

/// "New": made during a trip into the library.
class _NewMark extends StatelessWidget {
  const _NewMark({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      key: ValueKey(id),
      decoration: BoxDecoration(
          color: colors.tertiaryContainer,
          borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(AppLocalizations.of(context).makerNew,
            style: TextStyle(color: colors.onTertiaryContainer)),
      ),
    );
  }
}
