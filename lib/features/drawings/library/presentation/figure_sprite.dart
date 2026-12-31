// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show CutOutFrame;
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/glyph.dart';
import '../domain/figure_orientation.dart';
import '../domain/ids.dart';
import 'library_providers.dart';

/// A figure's cut-out sprite from the library (a placeholder icon while loading or if the file
/// is missing).
class FigureSprite extends ConsumerStatefulWidget {
  const FigureSprite(
      {super.key,
      required this.figure,
      this.pose,
      this.fit,
      this.framed = false});

  final FigureId figure;

  /// How it is turned (the display rule, ADR-0012): mirrored, then rotated; null = as drawn.
  final DisplayPose? pose;

  final BoxFit? fit;

  /// Shown as a cut-out in the look's frame (`CutOutFrame`: the theme's shadow or sticker
  /// edge), as large as its place allows: for the library's grids, choosers and pages. The
  /// screen needs the look's scope. False: the plain sprite ([fit] applies).
  final bool framed;

  /// A cheap fingerprint of a sprite's bytes: a rewritten sprite of the same length gets a
  /// new frame.
  static int _sampleOf(Uint8List bytes) {
    var hash = 17;
    final step = math.max(1, bytes.length ~/ 64);
    for (var i = 0; i < bytes.length; i += step) {
      hash = 0x1fffffff & (hash * 31 + bytes[i]);
    }
    return hash;
  }

  @override
  ConsumerState<FigureSprite> createState() => _FigureSpriteState();
}

class _FigureSpriteState extends ConsumerState<FigureSprite> {
  late Future<Uint8List?> _bytes = _read();
  StreamSubscription<void>? _changes;

  Future<Uint8List?> _read() =>
      ref.read(drawingLibraryProvider).spriteBytes(widget.figure);

  @override
  void initState() {
    super.initState();
    // A saved figure keeps its id when the review rewrites its sprite: read it again.
    _changes = ref.read(drawingLibraryProvider).changes.listen((_) {
      if (!mounted) return;
      final bytes = _read();
      setState(() {
        _bytes = bytes;
      });
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(FigureSprite old) {
    super.didUpdateWidget(old);
    if (old.figure != widget.figure) _bytes = _read();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.hasError ? null : snapshot.data;
        const empty = Center(child: Glyph(GlyphId.picture));
        if (bytes == null) return empty;
        // A sprite whose file is going (the figure is being deleted or put back while it
        // shows) reads as the empty mark, not as an error.
        // In a library grid the figure is a cut-out lying on the paper: the look's
        // shadow or sticker edge, made once per sprite and size.
        final Widget image = widget.framed
            ? Center(
                child: CutOutFrame(
                    image: MemoryImage(bytes),
                    placeholder: empty,
                    cacheKey: (
                    widget.figure.value,
                    bytes.length,
                    FigureSprite._sampleOf(bytes)
                  )))
            : Image.memory(bytes,
                fit: widget.fit ?? BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => empty);
        final pose = widget.pose;
        if (pose == null) return image;
        Widget turned =
            pose.mirrored ? Transform.flip(flipX: true, child: image) : image;
        if (pose.rotationDeg != 0) {
          // Counter-clockwise in degrees; Flutter turns clockwise in radians.
          turned = Transform.rotate(
              angle: -pose.rotationDeg * math.pi / 180, child: turned);
        }
        return turned;
      },
    );
  }
}
