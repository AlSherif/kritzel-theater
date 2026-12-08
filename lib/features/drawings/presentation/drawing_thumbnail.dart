// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/drawing.dart';
import 'drawings_providers.dart';

/// A saved drawing's thumbnail on a paper-coloured card; a placeholder while it loads or if its
/// file is missing.
class DrawingThumbnail extends ConsumerStatefulWidget {
  const DrawingThumbnail({super.key, required this.drawing});

  final Drawing drawing;

  @override
  ConsumerState<DrawingThumbnail> createState() => _DrawingThumbnailState();
}

class _DrawingThumbnailState extends ConsumerState<DrawingThumbnail> {
  late Future<Uint8List?> _bytes =
      ref.read(drawingLibraryProvider).thumbnailBytes(widget.drawing.id);

  @override
  void didUpdateWidget(DrawingThumbnail old) {
    super.didUpdateWidget(old);
    if (old.drawing.id != widget.drawing.id) {
      _bytes =
          ref.read(drawingLibraryProvider).thumbnailBytes(widget.drawing.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      key: ValueKey('drawing-${widget.drawing.id.value}'),
      clipBehavior: Clip.antiAlias,
      color: colors.surfaceContainerHighest,
      child: FutureBuilder<Uint8List?>(
        future: _bytes,
        builder: (context, snapshot) {
          final bytes = snapshot.hasError ? null : snapshot.data;
          if (bytes == null) {
            return Center(
                child: Icon(Icons.image_outlined,
                    size: 40, color: colors.onSurfaceVariant));
          }
          return Padding(
            padding: const EdgeInsets.all(6),
            child: Image.memory(bytes, fit: BoxFit.contain),
          );
        },
      ),
    );
  }
}
