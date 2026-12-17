// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/drawing.dart';
import 'library_providers.dart';

/// A saved drawing's thumbnail on a paper-coloured card; a placeholder while it loads or if its
/// file is missing. A drawing the AI analysed carries a small mark in its corner (plan
/// ai-scan).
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
    final card = Card(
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
    if (widget.drawing.analysedAt == null) return card;
    final label = AppLocalizations.of(context).drawingAnalyzed;
    return Stack(children: [
      Positioned.fill(child: card),
      Positioned(
        left: 8,
        bottom: 8,
        child: Tooltip(
          message: label,
          child: Semantics(
            label: label,
            child: Container(
              key: ValueKey('analysedMark-${widget.drawing.id.value}'),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                shape: BoxShape.circle,
                border: Border.all(color: colors.onSecondaryContainer),
              ),
              child: Icon(Icons.auto_awesome,
                  size: 18, color: colors.onSecondaryContainer),
            ),
          ),
        ),
      ),
    ]);
  }
}
