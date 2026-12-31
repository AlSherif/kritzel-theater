// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart';
import 'package:material_ui/material_ui.dart';

import '../../effects/effects.dart' show AudienceLimits;
import '../../looks/looks.dart' show LookCatalog;
import '../domain/stage_port.dart';
import '../domain/stage_style.dart';
import '../domain/theater_images.dart';
import 'caption_overlay.dart';
import 'stage_dress.dart';
import 'theater_game.dart';

/// A small live stage for the theater settings: two placeholder figures take turns "speaking" a
/// short line every 2.5 s with the chosen speaker cue and caption style (no voice), in a rainy
/// autumn scene look ([previewLook]) as the chosen [weatherLooks] plays it. A change of
/// [cueStyle], [captionStyle], [captionBackground], [captionFont] or [weatherLooks] shows at
/// once.
class StagePreview extends StatefulWidget {
  const StagePreview({
    super.key,
    required this.cueStyle,
    required this.captionStyle,
    this.captionBackground = CaptionBackground.soft,
    this.captionFont,
    this.dress = const PlainStageDress(),
    this.weatherLooks = WeatherLooks.automatic,
    required this.looks,
    this.animate = true,
  });

  final SpeakerCueStyle cueStyle;
  final CaptionStyle captionStyle;

  /// The caption background and font (null: the dress's own) and who draws the captions.
  final CaptionBackground captionBackground;
  final String? captionFont;
  final StageDress dress;

  /// Whether the scene looks colour the stage (plan scene-looks, Decision 6).
  final WeatherLooks weatherLooks;

  /// The look definitions (the caller's `lookCatalogProvider`; review "Lighting & looks", F5).
  final Future<LookCatalog> Function() looks;

  /// Whether the stage runs; false keeps it still (widget tests that settle).
  final bool animate;

  @override
  State<StagePreview> createState() => _StagePreviewState();
}

const _first = RoleId('first');
const _second = RoleId('second');

/// How long a preview line shows, and the pause before the next one (together 2.5 s).
const _lineTime = Duration(milliseconds: 2200);
const _pauseTime = Duration(milliseconds: 300);

/// The preview's scene look: rain in autumn shows what "Weather looks" changes (the tints go,
/// the rain stays).
final previewLook =
    SceneLook(weather: LookIds.rainy, season: const LookId('autumn'));

class _StagePreviewState extends State<StagePreview> {
  TheaterGame? _game;
  var _disposed = false;

  /// The figures' names as the game was built with them (the placeholder labels).
  var _names = ('', '');

  final _scene = Scene(
    id: 'preview',
    transition: const Cut(),
    look: previewLook,
    onStage: const [
      Placement(role: _first, at: StagePoint(0.3, 0.88)),
      Placement(role: _second, at: StagePoint(0.7, 0.88), facing: Facing.left),
    ],
  );

  TheaterGame _gameFor(AppLocalizations l10n) => _game ??= () {
        _names = (l10n.stagePreviewFirstName, l10n.stagePreviewSecondName);
        final game = TheaterGame(
          cast: [
            CastMember(
                id: _first,
                name: l10n.stagePreviewFirstName,
                figure: const FigureRef('preview-first')),
            CastMember(
                id: _second,
                name: l10n.stagePreviewSecondName,
                figure: const FigureRef('preview-second')),
          ],
          scenes: [_scene],
          images: const _NoImages(),
          cueStyle: widget.cueStyle,
        );
        if (!widget.animate) game.paused = true;
        unawaited(game.loaded.then((_) => _useLooks(game)));
        unawaited(game.loaded.then((_) => _play(game)));
        return game;
      }();

  /// Reads the definitions and plays the preview's look with the chosen setting; without them
  /// the preview plays as drawn.
  Future<void> _useLooks(TheaterGame game) async {
    try {
      final looks = await widget.looks();
      if (_disposed) return;
      _looks = looks;
      // No story here, and the AI audience setting is not the theater's: the little ones'
      // limits, the safe side (review G1, plan review-fixes-easy-ai-access Decision 2).
      game.useLooks(looks,
          weatherLooks: widget.weatherLooks.on,
          limits: AudienceLimits.youngChildren);
    } on Object catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'theater',
        context: ErrorDescription('while reading the look definitions'),
      ));
    }
  }

  LookCatalog? _looks;

  Future<void> _play(TheaterGame game) async {
    await game.beginScene(0, _scene);
    var first = true;
    while (true) {
      if (_disposed || !mounted) return;
      final l10n = AppLocalizations.of(context);
      game.showCaption(first
          ? Caption(
              speakerName: _names.$1,
              text: l10n.stagePreviewFirstLine,
              role: _first)
          : Caption(
              speakerName: _names.$2,
              text: l10n.stagePreviewSecondLine,
              role: _second));
      await game.wait(_lineTime);
      if (_disposed) return;
      game.clearCaption();
      await game.wait(_pauseTime);
      first = !first;
    }
  }

  @override
  void didUpdateWidget(StagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    _game?.cueStyle = widget.cueStyle;
    final looks = _looks;
    if (looks != null && widget.weatherLooks != oldWidget.weatherLooks) {
      _game?.useLooks(looks,
          weatherLooks: widget.weatherLooks.on,
          limits: AudienceLimits.youngChildren);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _game?.caption.dispose();
    _game?.speakerHead.dispose();
    _game?.captionFacts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = _gameFor(AppLocalizations.of(context))
      ..reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AspectRatio(
      key: const ValueKey('stagePreview'),
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            fit: StackFit.expand,
            children: [
              GameWidget(game: game),
              CaptionOverlay(
                caption: game.caption,
                stageBox: Offset.zero & constraints.biggest,
                style: widget.captionStyle,
                background: widget.captionBackground,
                fontFamily: widget.captionFont,
                facts: game.captionFacts,
                dress: widget.dress,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The preview has no drawings: both figures are placeholders.
class _NoImages implements TheaterImages {
  const _NoImages();

  @override
  Future<FigureImage?> figure(FigureRef figure) async => null;

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => const [];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}
