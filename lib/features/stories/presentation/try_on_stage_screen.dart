// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/stage_preview.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_library.dart';
import '../domain/stage_set_show.dart';
import 'stage_set_canvas.dart';
import 'stage_theater_images.dart';
import 'stories_providers.dart';
import 'preview_backdrops.dart';

/// "Try on stage": pick what to play on (plain paper, a stage set, a drawing or a drawing's
/// original setup) and up to four figures from any drawing, then watch them in a short
/// automatic show in the theater. A stage set brings its live figures in place (ADR-0015); the
/// extra figures fill the rest of the cast. Nothing is saved.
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
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  late final StageSetLibrary _stageSets = ref.read(stageSetLibraryProvider);
  _Library? _data;
  ShowChoice _choice = const PaperShow();
  ResolvedBackdrop? _resolved;
  bool _resolving = false;
  bool _starting = false;

  /// The chosen stage set's live figures, in cast order (all of them; the show casts what fits).
  List<PlacedFigure> _stageCast = const [];

  /// Chosen figures in show order; figures of an original setup come first, in place.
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
      _resolved = null;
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
            : stageSetCast(set.screens.first,
                available: (f) => known.contains(f.id)).cast;
      });
      return;
    }
    ResolvedBackdrop? resolved;
    var failed = false;
    try {
      resolved = await resolveBackdrop(
          choice, _library, ref.read(actorFreeBackdropsProvider));
    } catch (_) {
      // Making the actor-free drawing failed (an unreadable file): tell, stay usable.
      failed = true;
    }
    if (!mounted || _choice != choice) return;
    if (failed) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).actionFailed)));
    }
    setState(() {
      _resolved = resolved;
      _resolving = false;
      _chosen.addAll([
        for (final f in resolved?.inPlace ?? const <ShowFigure>[])
          FigureId(f.figure.id)
      ].take(ScriptLimits.maxCharacters));
    });
  }

  List<ShowFigure> get _inPlace => _resolved?.inPlace ?? const [];

  /// Places left for extra figures (a stage set's live figures come first).
  int get _room =>
      ScriptLimits.maxCharacters -
      _stageCast.length.clamp(0, ScriptLimits.maxCharacters);

  void _toggle(FigureId id) {
    setState(() {
      if (!_chosen.remove(id) && _chosen.length < _room) {
        _chosen.add(id);
      }
    });
  }

  ShowTexts _texts(AppLocalizations l10n) => (
        opening: l10n.showOpening,
        hello: l10n.showHello,
        helloUnnamed: l10n.showHelloUnnamed,
        ending: l10n.showEnding,
        unnamed: l10n.figureUnnamed,
      );

  Future<void> _play(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final data = _data!;
    if (_choice case StageSetShow(:final stageSet)) {
      await _playStageSet(context, stageSet, data);
      return;
    }
    final byId = {for (final f in data.figures) f.id: f};
    final inPlace = {for (final f in _inPlace) FigureId(f.figure.id): f};
    final figures = [
      for (final id in _chosen)
        if (inPlace[id] case final placed?)
          placed
        else if (byId[id] case final figure?)
          showFigure(figure),
    ];
    final script = buildPreviewScript(
      backdrop: _resolved?.backdrop ?? Backdrop.paper,
      figures: figures,
      texts: _texts(l10n),
    );
    _open(context, script);
  }

  /// Plays [id]: its flat image (painted now if needed; a preview with the live figures that
  /// don't fit into the cast painted still), its live figures in place, then the extras.
  Future<void> _playStageSet(
      BuildContext context, StageSetId id, _Library data) async {
    final l10n = AppLocalizations.of(context);
    final texts = _texts(l10n);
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
    final screen = set.screens.first;
    final (:cast, :overflow) = stageSetCast(screen,
        extras: extras.length,
        available: (f) => byId.containsKey(FigureId(f.id)));
    final flats = ref.read(stageSetFlatsProvider);
    final previews = <String, Uint8List>{};
    DrawingRef? flat;
    try {
      if (overflow.isEmpty) {
        flat = switch (await flats.flatOf(set.id, screen)) {
          final f? => DrawingRef(f.value),
          null => null,
        };
      } else {
        final key = 'preview-${newStageSetId()}';
        previews[key] = await flats.previewFlat(screen, overflow);
        flat = DrawingRef(key);
      }
    } catch (_) {
      // Painting failed (an unreadable file): play on paper and tell.
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      }
    }
    if (!mounted || !context.mounted) return;
    setState(() => _starting = false);
    _open(
        context,
        buildStageSetShow(set,
            flats: {if (flat != null) screen.id: flat},
            cast: cast,
            extras: extras,
            texts: texts),
        previews: previews);
  }

  void _open(BuildContext context, StoryScript script,
      {Map<String, Uint8List> previews = const {}}) {
    switch (validateScript(script)) {
      case ValidScript valid:
        final languageCode = Localizations.localeOf(context).languageCode;
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => TheaterScreen(
            script: valid,
            language: languageCode == 'de' ? 'de-DE' : 'en-US',
            images:
                StageTheaterImages(_library, ref.read(stageSetLibraryProvider)),
            voice: widget.voice,
          ),
        ));
      case InvalidScript(:final issues):
        // The builder only makes valid scripts (covered by tests); guard against a broken edit.
        throw StateError('The preview script is invalid: $issues');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data;
    final busy = data == null || _resolving || _starting;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tryOnStage)),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('tryPlay'),
        onPressed: busy ? null : () => _play(context),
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
    bool hasActors(Drawing d) =>
        data.figures.any((f) => f.drawing == d.id && f.role.isActor);
    final inPlaceIds = {for (final f in _inPlace) FigureId(f.figure.id)};
    final byId = {for (final f in data.figures) f.id: f};
    // Figures of the chosen stage set aren't offered again (they would show twice).
    final inStageSet = switch (_choice) {
      StageSetShow(:final stageSet) => {
          for (final set in data.stageSets)
            if (set.id == stageSet)
              for (final f in set.screens.first.figures) FigureId(f.figure.id),
        },
      _ => const <FigureId>{},
    };
    bool offered(Figure f) =>
        f.plate == null &&
        !inPlaceIds.contains(f.id) &&
        !inStageSet.contains(f.id);
    // Any figure can be cast (ADR-0011); the suggestion only sorts: suggested actors first.
    final castChoices = [
      for (final id in inPlaceIds)
        if (byId[id] case final f?) f,
      for (final f in data.figures)
        if (offered(f) && f.role == SuggestedRole.actor) f,
      for (final f in data.figures)
        if (offered(f) && f.role != SuggestedRole.actor) f,
    ];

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
                        child: StageSetCanvas(
                            screen: set.screens.first, figures: byId),
                      ),
                    )),
              for (final drawing in scanned) ...[
                if (hasActors(drawing))
                  choice(
                      'tryBackdrop-setup-${drawing.id.value}',
                      OriginalSetupShow(drawing.id),
                      l10n.backdropOriginalSetup,
                      DrawingThumbnail(drawing: drawing)),
                choice(
                    'tryBackdrop-drawing-${drawing.id.value}',
                    ImageShow(drawing.id),
                    l10n.backdropWholeDrawing,
                    DrawingThumbnail(drawing: drawing)),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.tryCast(ScriptLimits.maxCharacters),
            style: textTheme.titleLarge),
        const SizedBox(height: 8),
        if (_resolving)
          const Center(child: CircularProgressIndicator())
        else if (castChoices.isEmpty && _stageCast.isEmpty)
          Text(l10n.tryNoFigures, key: const ValueKey('tryNoFigures'))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            // A stage set's live figures play in any case (the first four by role).
            for (final placed in _stageCast.take(ScriptLimits.maxCharacters))
              _ChoiceCard(
                key: ValueKey('tryStageFigure-${placed.id.value}'),
                label: placed.name ?? l10n.figureUnnamed,
                selected: true,
                onTap: () {},
                width: 120,
                child: FigureSprite(figure: FigureId(placed.figure.id)),
              ),
            for (final figure in castChoices)
              _ChoiceCard(
                key: ValueKey('tryFigure-${figure.id.value}'),
                label: figure.name ?? l10n.figureUnnamed,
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
