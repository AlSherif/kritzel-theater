// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show ScreenHint, VoiceSource;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/stage_preview.dart';
import 'show_choice.dart';
import 'stage_set_play.dart';

/// "Try on stage": pick what to play on (plain paper, a stage set or a drawing) and up to four
/// figures from any drawing, then watch them in a short automatic show in the theater. A stage
/// set brings its live figures in place and is played through screen by screen (ADR-0015,
/// [playStageSet]); the extra figures fill the rest of the cast, entering on the first screen.
/// Nothing is saved.
class TryOnStageScreen extends ConsumerStatefulWidget {
  const TryOnStageScreen({super.key, this.choice, this.voice});

  /// Preselected choice (from the library).
  final ShowChoice? choice;

  /// The theater's voice; null = the device's text-to-speech (tests pass a fake).
  final VoiceSource? voice;

  @override
  ConsumerState<TryOnStageScreen> createState() => _TryOnStageScreenState();
}

typedef _Library = ({
  List<Drawing> drawings,
  List<StageSet> stageSets,
  List<Figure> figures,
});

class _TryOnStageScreenState extends ConsumerState<TryOnStageScreen> {
  late final FigureCatalog _library = ref.read(figureCatalogProvider);
  late final StageSetCatalog _stageSets = ref.read(stageSetCatalogProvider);
  _Library? _data;
  ShowChoice _choice = const PaperShow();
  Backdrop? _backdrop;
  bool _resolving = false;
  bool _starting = false;

  /// The chosen stage set's live figures, in cast order (all of them; the show casts what fits).
  List<PlacedFigure> _stageCast = const [];

  /// Chosen figures in show order.
  final _chosen = <FigureId>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = (
      drawings: await _library.drawings(),
      stageSets: await _stageSets.stageSets(),
      figures: await _library.figures(withPlates: true),
    );
    if (!mounted) return;
    setState(() => _data = data);
    if (widget.choice case final choice?) await _pick(choice);
  }

  Future<void> _pick(ShowChoice choice) async {
    setState(() {
      _choice = choice;
      _backdrop = null;
      _stageCast = const [];
      _resolving = choice is! PaperShow;
      _chosen.clear();
    });
    if (choice is PaperShow) return;
    if (choice case StageSetShow(:final stageSet)) {
      StageSet? set;
      try {
        set = await _stageSets.stageSet(stageSet);
      } catch (_) {
        // Unreadable: no cast to preselect; playing it tells.
      }
      final known = {for (final f in _data!.figures) f.id.value};
      if (!mounted || _choice != choice) return;
      setState(() {
        _resolving = false;
        _stageCast = set == null
            ? const []
            : stageSetCasting(set, available: (f) => known.contains(f.id)).cast;
      });
      return;
    }
    Backdrop? backdrop;
    var failed = false;
    try {
      backdrop = await resolveBackdrop(choice, _library);
    } catch (_) {
      // An unreadable library: tell, stay usable.
      failed = true;
    }
    if (!mounted || _choice != choice) return;
    if (failed) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
    }
    setState(() {
      _backdrop = backdrop;
      _resolving = false;
    });
  }

  /// Places left for extra figures (a stage set's live figures come first).
  int get _room =>
      ScriptLimits.maxCharacters -
      _stageCast.length.clamp(0, ScriptLimits.maxCharacters);

  /// Nobody would play: no stage set (whose own figures play) and no figure chosen.
  bool get _nobody => _choice is! StageSetShow && _chosen.isEmpty;

  void _toggle(FigureId id) {
    setState(() {
      if (!_chosen.remove(id) && _chosen.length < _room) {
        _chosen.add(id);
      }
    });
  }

  Future<void> _play(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final data = _data!;
    if (_choice case StageSetShow(:final stageSet)) {
      await _playStageSet(context, stageSet, data);
      return;
    }
    final byId = {for (final f in data.figures) f.id: f};
    final figures = [
      for (final id in _chosen)
        if (byId[id] case final figure?) showFigure(figure),
    ];
    final script = buildPreviewScript(
      backdrop: _backdrop ?? Backdrop.paper,
      figures: figures,
      texts: showTexts(l10n),
    );
    openShow(context, ProviderScope.containerOf(context, listen: false), script,
        voice: widget.voice);
  }

  /// Plays [id] through ([playStageSet]): its screens with their live figures in place, then
  /// the extras entering on the first screen.
  Future<void> _playStageSet(
      BuildContext context, StageSetId id, _Library data) async {
    final l10n = AppLocalizations.of(context);
    StageSet? set;
    try {
      set = await _stageSets.stageSet(id);
    } catch (_) {
      // Told below, like a stage set that is gone.
    }
    if (!context.mounted) return;
    if (set == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      return;
    }
    setState(() => _starting = true);
    final byId = {for (final f in data.figures) f.id: f};
    final extras = [
      for (final figureId in _chosen)
        if (byId[figureId] case final figure?) showFigure(figure),
    ];
    try {
      await playStageSet(
          context, ProviderScope.containerOf(context, listen: false), set,
          available: (f) => byId.containsKey(FigureId(f.id)),
          extras: extras,
          voice: widget.voice);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data;
    final busy = data == null || _resolving || _starting;
    final scheme = Theme.of(context).colorScheme;
    // Paper or an image with nobody chosen would be an empty show (usability review U15).
    final ready = !busy && !_nobody;
    return Scaffold(
      appBar: AppBar(
          title: Text(l10n.tryOnStage),
          actions: [ScreenHint(id: 'tryOnStage', text: l10n.hintTryOnStage)]),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('tryPlay'),
        // A FAB doesn't look disabled by itself.
        backgroundColor: ready ? null : scheme.surfaceContainerHighest,
        foregroundColor:
            ready ? null : scheme.onSurface.withValues(alpha: 0.38),
        onPressed: ready ? () => _play(context) : null,
        icon: const Icon(Icons.play_arrow, size: 36),
        label: Text(l10n.tryPlay),
      ),
      body: SafeArea(
        child: data == null
            ? const Center(child: CircularProgressIndicator())
            : _content(context, data),
      ),
    );
  }

  Widget _content(BuildContext context, _Library data) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final scanned = [
      for (final d in data.drawings)
        if (d.origin is Scanned) d
    ];
    final byId = {for (final f in data.figures) f.id: f};
    // Figures of the chosen stage set aren't offered again (they would show twice).
    final inStageSet = switch (_choice) {
      StageSetShow(:final stageSet) => {
          for (final set in data.stageSets)
            if (set.id == stageSet)
              for (final screen in set.screens)
                for (final f in screen.figures) FigureId(f.figure.id),
        },
      _ => const <FigureId>{},
    };
    bool offered(Figure f) => f.plate == null && !inStageSet.contains(f.id);
    // Any figure can be cast (ADR-0011); the default role only sorts: actors first.
    final castChoices = [
      for (final f in data.figures)
        if (offered(f) && f.defaultRole == DefaultRole.actor) f,
      for (final f in data.figures)
        if (offered(f) && f.defaultRole != DefaultRole.actor) f,
    ];

    // Unnamed figures are numbered so they can be told apart (U15: all said "Figure").
    var unnamed = 0;
    final stageLabels = [
      for (final placed in _stageCast.take(ScriptLimits.maxCharacters))
        placed.name ?? l10n.figureNumbered(++unnamed),
    ];
    final castLabels = {
      for (final f in castChoices)
        f.id: f.name ?? l10n.figureNumbered(++unnamed),
    };

    Widget choice(
            String key, ShowChoice choice, String label, Widget preview) =>
        _ChoiceCard(
          key: ValueKey(key),
          label: label,
          selected: _choice == choice,
          onTap: () => _pick(choice),
          child: preview,
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 120),
      children: [
        Text(l10n.tryBackdrop, style: textTheme.titleLarge),
        const SizedBox(height: 8),
        SizedBox(
          height: 150,
          // A row (not a lazy list): a family has a handful of backdrops, all reachable.
          child: SingleChildScrollView(
            key: const ValueKey('tryBackdrops'),
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              choice('tryBackdrop-paper', const PaperShow(), l10n.tryPaper,
                  const ColoredBox(color: Color(0xFFFFF8E7))),
              for (final set in data.stageSets)
                choice(
                    'tryBackdrop-stageSet-${set.id.value}',
                    StageSetShow(set.id),
                    set.title ?? l10n.stageSetUnnamed,
                    Center(
                      child: AspectRatio(
                        aspectRatio: StageFrame.aspectRatio,
                        child: ScreenCountBadge(
                          screens: set.screens.length,
                          child: StageSetCanvas(
                              screen: set.screens.first, figures: byId),
                        ),
                      ),
                    )),
              for (final drawing in scanned)
                choice(
                    'tryBackdrop-drawing-${drawing.id.value}',
                    ImageShow(drawing.id),
                    l10n.backdropWholeDrawing,
                    DrawingThumbnail(drawing: drawing)),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.tryCast(ScriptLimits.maxCharacters),
            style: textTheme.titleLarge),
        if (_nobody && castChoices.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(l10n.tryPickSomeone,
                key: const ValueKey('tryPickSomeone'),
                style: textTheme.bodyMedium),
          ),
        const SizedBox(height: 8),
        if (_resolving)
          const Center(child: CircularProgressIndicator())
        else if (castChoices.isEmpty && _stageCast.isEmpty)
          Text(l10n.tryNoFigures, key: const ValueKey('tryNoFigures'))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            // A stage set's live figures play in any case (the first four by role).
            for (final (i, placed)
                in _stageCast.take(ScriptLimits.maxCharacters).indexed)
              _ChoiceCard(
                key: ValueKey('tryStageFigure-${placed.id.value}'),
                label: stageLabels[i],
                selected: true,
                onTap: () {},
                width: 120,
                child: FigureSprite(figure: FigureId(placed.figure.id)),
              ),
            for (final figure in castChoices)
              _ChoiceCard(
                key: ValueKey('tryFigure-${figure.id.value}'),
                label: castLabels[figure.id]!,
                selected: _chosen.contains(figure.id),
                onTap: () => _toggle(figure.id),
                width: 120,
                child: FigureSprite(figure: figure.id),
              ),
          ]),
      ],
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
    this.width = 170,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: SizedBox(
        width: width,
        height: 140,
        child: Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
                color: selected ? colors.primary : colors.outlineVariant,
                width: selected ? 4 : 1),
          ),
          color: selected ? colors.primaryContainer : null,
          child: InkWell(
            onTap: onTap,
            child: Column(children: [
              Expanded(
                  child:
                      Padding(padding: const EdgeInsets.all(6), child: child)),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
