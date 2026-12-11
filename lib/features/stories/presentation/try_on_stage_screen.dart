// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/stage_preview.dart';
import 'stage_theater_images.dart';
import 'stories_providers.dart';
import 'preview_backdrops.dart';

/// "Try on stage": pick a backdrop (plain paper, a composed backdrop, a drawing, an actor-free
/// drawing or a drawing's original setup) and up to four figures from any drawing, then watch
/// them in a short automatic show in the theater. Nothing is saved.
class TryOnStageScreen extends ConsumerStatefulWidget {
  const TryOnStageScreen({super.key, this.backdrop, this.voice});

  /// Preselected backdrop (from the library).
  final StageBackdrop? backdrop;

  /// The theater's voice; null = the device's text-to-speech (tests pass a fake).
  final VoiceSource? voice;

  @override
  ConsumerState<TryOnStageScreen> createState() => _TryOnStageScreenState();
}

typedef _Library = ({
  List<Drawing> drawings,
  List<SavedBackdrop> backdrops,
  List<Figure> figures,
});

class _TryOnStageScreenState extends ConsumerState<TryOnStageScreen> {
  late final DrawingLibrary _library = ref.read(drawingLibraryProvider);
  _Library? _data;
  StageBackdrop? _backdrop;
  ResolvedBackdrop? _resolved;
  bool _resolving = false;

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
      backdrops: await _library.backdrops(),
      figures: await _library.figures(),
    );
    if (!mounted) return;
    setState(() => _data = data);
    if (widget.backdrop case final backdrop?) await _pick(backdrop);
  }

  Future<void> _pick(StageBackdrop? backdrop) async {
    setState(() {
      _backdrop = backdrop;
      _resolved = null;
      _resolving = backdrop != null;
      _chosen.clear();
    });
    if (backdrop == null) return;
    ResolvedBackdrop? resolved;
    var failed = false;
    try {
      resolved = await resolveBackdrop(
          backdrop,
          _library,
          ref.read(actorFreeBackdropsProvider),
          ref.read(backdropFlatsProvider));
    } catch (_) {
      // Making the actor-free drawing failed (an unreadable file): tell, stay usable.
      failed = true;
    }
    if (!mounted || _backdrop != backdrop) return;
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

  void _toggle(FigureId id) {
    setState(() {
      if (!_chosen.remove(id) && _chosen.length < ScriptLimits.maxCharacters) {
        _chosen.add(id);
      }
    });
  }

  void _play(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _data!;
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
      texts: (
        opening: l10n.showOpening,
        hello: l10n.showHello,
        helloUnnamed: l10n.showHelloUnnamed,
        ending: l10n.showEnding,
        unnamed: l10n.figureUnnamed,
      ),
    );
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
    final busy = data == null || _resolving;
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
    final byDrawing = {for (final d in data.drawings) d.id: d};
    bool hasActors(Drawing d) =>
        data.figures.any((f) => f.drawing == d.id && f.role.isActor);
    final inPlaceIds = {for (final f in _inPlace) FigureId(f.figure.id)};
    final byId = {for (final f in data.figures) f.id: f};
    // Figures painted into a saved backdrop (its items and the kept figures of its drawing)
    // aren't offered again (they would show twice).
    final inBackdrop = switch (_backdrop) {
      SavedStageBackdrop(:final backdrop) => {
          for (final b in data.backdrops)
            if (b.id == backdrop) ...{
              for (final item in b.items) item.figure,
              // Only figures that existed when the flat image was rendered are in it.
              if (b.base case final DrawingBase base)
                for (final f in data.figures)
                  if (f.drawing == base.drawing &&
                      base.choiceFor(f) == BaseFigureChoice.keep &&
                      !f.createdAt.isAfter(
                          byDrawing[b.flat]?.createdAt ?? DateTime.now()))
                    f.id,
            },
        },
      _ => const <FigureId>{},
    };
    bool offered(Figure f) =>
        !inPlaceIds.contains(f.id) && !inBackdrop.contains(f.id);
    // Any figure can be cast (ADR-0011); the suggestion only sorts: suggested actors first.
    final castChoices = [
      for (final id in inPlaceIds)
        if (byId[id] case final f?) f,
      for (final f in data.figures)
        if (offered(f) && f.role == SuggestedRole.actor) f,
      for (final f in data.figures)
        if (offered(f) && f.role != SuggestedRole.actor) f,
    ];

    Widget choice(String key, StageBackdrop? backdrop, String label,
            Widget preview) =>
        _ChoiceCard(
          key: ValueKey(key),
          label: label,
          selected: _backdrop == backdrop,
          onTap: () => _pick(backdrop),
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
              choice('tryBackdrop-paper', null, l10n.tryPaper,
                  const ColoredBox(color: Color(0xFFFFF8E7))),
              for (final saved in data.backdrops)
                choice(
                    'tryBackdrop-saved-${saved.id.value}',
                    SavedStageBackdrop(saved.id),
                    saved.name ?? l10n.layoutUnnamed,
                    switch (byDrawing[saved.flat]) {
                      final flat? => DrawingThumbnail(drawing: flat),
                      null => const Icon(Icons.dashboard_customize, size: 48),
                    }),
              for (final drawing in scanned) ...[
                if (hasActors(drawing))
                  choice(
                      'tryBackdrop-setup-${drawing.id.value}',
                      OriginalSetupBackdrop(drawing.id),
                      l10n.backdropOriginalSetup,
                      DrawingThumbnail(drawing: drawing)),
                choice(
                    'tryBackdrop-drawing-${drawing.id.value}',
                    DrawingStageBackdrop(drawing.id),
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
        else if (castChoices.isEmpty)
          Text(l10n.tryNoFigures, key: const ValueKey('tryNoFigures'))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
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
