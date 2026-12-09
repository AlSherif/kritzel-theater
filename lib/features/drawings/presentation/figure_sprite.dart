// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/ids.dart';
import 'drawings_providers.dart';

/// A figure's cut-out sprite from the library (a placeholder icon while loading or if the file
/// is missing).
class FigureSprite extends ConsumerStatefulWidget {
  const FigureSprite(
      {super.key, required this.figure, this.flipped = false, this.fit});

  final FigureId figure;

  /// Mirrored horizontally.
  final bool flipped;

  final BoxFit? fit;

  @override
  ConsumerState<FigureSprite> createState() => _FigureSpriteState();
}

class _FigureSpriteState extends ConsumerState<FigureSprite> {
  late Future<Uint8List?> _bytes =
      ref.read(drawingLibraryProvider).spriteBytes(widget.figure);

  @override
  void didUpdateWidget(FigureSprite old) {
    super.didUpdateWidget(old);
    if (old.figure != widget.figure) {
      _bytes = ref.read(drawingLibraryProvider).spriteBytes(widget.figure);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.hasError ? null : snapshot.data;
        if (bytes == null) {
          return Center(
              child: Icon(Icons.image_outlined,
                  color: Theme.of(context).colorScheme.onSurfaceVariant));
        }
        final image = Image.memory(bytes,
            fit: widget.fit ?? BoxFit.contain, gaplessPlayback: true);
        return widget.flipped
            ? Transform.flip(flipX: true, child: image)
            : image;
      },
    );
  }
}
