// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/drawing.dart';
import '../domain/ids.dart';
import 'drawing_thumbnail.dart';
import 'library_providers.dart';

/// A picture known by its id only, as the library shows it ([DrawingThumbnail]): for a link
/// to it from another thing's page (ADR-0033). An empty-picture mark while it loads or when it
/// is gone.
class PicturePreview extends ConsumerStatefulWidget {
  const PicturePreview({super.key, required this.picture});

  final DrawingId picture;

  @override
  ConsumerState<PicturePreview> createState() => _PicturePreviewState();
}

class _PicturePreviewState extends ConsumerState<PicturePreview> {
  late Future<Drawing?> _drawing = _find();

  Future<Drawing?> _find() async {
    try {
      return await ref.read(drawingLibraryProvider).drawing(widget.picture);
    } on Object {
      return null;
    }
  }

  @override
  void didUpdateWidget(PicturePreview old) {
    super.didUpdateWidget(old);
    if (old.picture != widget.picture) _drawing = _find();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Drawing?>(
        future: _drawing,
        builder: (context, snapshot) => switch (snapshot.data) {
          final drawing? => DrawingThumbnail(drawing: drawing),
          null => Center(
              child: Icon(Icons.image_outlined,
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        },
      );
}
