// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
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
