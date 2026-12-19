// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/stage_port.dart';
import '../domain/stage_style.dart';
import '../domain/theater_images.dart';
import 'caption_overlay.dart';
import 'theater_game.dart';

/// A small live stage for the theater settings: two placeholder figures take turns "speaking" a
/// short line every 2.5 s with the chosen speaker cue and caption style (no voice). A change of
/// [cueStyle] or [captionStyle] shows at once.
class StagePreview extends StatefulWidget {
  const StagePreview({
    super.key,
    required this.cueStyle,
    required this.captionStyle,
    this.animate = true,
  });

  final SpeakerCueStyle cueStyle;
  final CaptionStyle captionStyle;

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

class _StagePreviewState extends State<StagePreview> {
  TheaterGame? _game;
  var _disposed = false;

  /// The figures' names as the game was built with them (the placeholder labels).
  var _names = ('', '');

  final _scene = Scene(
    id: 'preview',
    transition: const Cut(),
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
        unawaited(game.loaded.then((_) => _play(game)));
        return game;
      }();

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
  }

  @override
  void dispose() {
    _disposed = true;
    _game?.caption.dispose();
    _game?.speakerHead.dispose();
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
                stageHeight: constraints.maxHeight,
                style: widget.captionStyle,
                speakerHead: game.speakerHead,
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
}
