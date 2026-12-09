// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/drawing.dart';
import 'drawing_thumbnail.dart';
import 'drawings_providers.dart';
import 'review_screen.dart';

/// "My drawings": every saved drawing, newest first, as a grid of thumbnails; a tap opens the
/// drawing's figures in the review. Reloads after every library change.
class MyDrawingsScreen extends ConsumerStatefulWidget {
  const MyDrawingsScreen({super.key});

  @override
  ConsumerState<MyDrawingsScreen> createState() => _MyDrawingsScreenState();
}

class _MyDrawingsScreenState extends ConsumerState<MyDrawingsScreen> {
  late Future<List<Drawing>> _drawings;
  StreamSubscription<void>? _changes;

  @override
  void initState() {
    super.initState();
    final library = ref.read(drawingLibraryProvider);
    _drawings = library.drawings();
    _changes = library.changes
        .listen((_) => setState(() => _drawings = library.drawings()));
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myDrawings)),
      body: SafeArea(
        child: FutureBuilder<List<Drawing>>(
          future: _drawings,
          builder: (context, snapshot) {
            final drawings =
                snapshot.hasError ? const <Drawing>[] : snapshot.data;
            if (drawings == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (drawings.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l10n.myDrawingsEmpty,
                      key: const ValueKey('myDrawingsEmpty'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
              );
            }
            return GridView.builder(
              key: const ValueKey('myDrawingsGrid'),
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemCount: drawings.length,
              itemBuilder: (context, index) => InkWell(
                key: ValueKey('openDrawing-${drawings[index].id.value}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) =>
                        FigureReviewScreen(drawings: [drawings[index]]))),
                child: DrawingThumbnail(drawing: drawings[index]),
              ),
            );
          },
        ),
      ),
    );
  }
}
