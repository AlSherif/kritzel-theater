// SPDX-License-Identifier: AGPL-3.0-or-later

// Debug-only entry point for agent-driven usability reviews with Marionette MCP
// (docs/evaluations/usability-review.md). It lives outside lib/ so the
// Marionette binding never reaches release or F-Droid builds:
//
//   flutter run -t tool/marionette_main.dart -d <simulator> \
//     --dart-define=REVIEW_PHOTOS=<absolute path to test/fixtures/drawings/real>
//
// It wires the app like lib/main.dart, with three review aids:
// - the Marionette binding (with the material_ui integration);
// - MarionetteDeviceConfig, so the agent can sweep text scale and dark mode;
// - with REVIEW_PHOTOS set (simulator only: it reads a host folder), a photo
//   source that hands over fixture photos instead of the native camera and
//   picker, which Marionette can't drive. Queue them with the custom extension
//   `review.queuePhotos` (names, comma-separated); an empty queue acts like a
//   cancelled picker.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:marionette_flutter/marionette_flutter.dart';
import 'package:marionette_material/marionette_material.dart';

const _photoDir = String.fromEnvironment('REVIEW_PHOTOS');

void main() {
  if (!kDebugMode) {
    throw StateError('tool/marionette_main.dart is for debug runs only.');
  }
  MarionetteBinding.ensureInitialized(
    const MarionetteConfiguration().withMaterialUi(),
  );
  final source = _photoDir.isEmpty ? null : _ReviewPhotoSource(_photoDir);
  if (source != null) {
    registerMarionetteExtension(
      name: 'review.queuePhotos',
      description: 'Queues fixture photos (file names in REVIEW_PHOTOS, '
          'comma-separated) for the next "take photo" or "pick photos".',
      callback: (params) async {
        final names = (params['names'] ?? '')
            .split(',')
            .map((n) => n.trim())
            .where((n) => n.isNotEmpty)
            .toList();
        final missing = [
          for (final n in names)
            if (!File('$_photoDir/$n').existsSync()) n,
        ];
        if (missing.isNotEmpty) {
          return MarionetteExtensionResult.invalidParams(
              'Not found in $_photoDir: ${missing.join(', ')}');
        }
        source.queue = names;
        return MarionetteExtensionResult.success({'queued': names});
      },
    );
  }
  runApp(MarionetteDeviceConfig(
    child: ProviderScope(
      overrides: [
        if (source != null) photoSourceProvider.overrideWithValue(source),
      ],
      child: const KritzelTheaterApp(),
    ),
  ));
}

/// Hands over the queued fixture photos once, then nothing (like a cancel).
class _ReviewPhotoSource implements PhotoSource {
  _ReviewPhotoSource(this.dir);

  final String dir;
  List<String> queue = const [];

  List<PickedPhoto> _take(int limit) {
    final picked = [
      for (final n in queue.take(limit)) _FilePhoto(File('$dir/$n')),
    ];
    queue = const [];
    return picked;
  }

  @override
  Future<PickedPhoto?> takePhoto() async {
    final picked = _take(1);
    return picked.isEmpty ? null : picked.first;
  }

  @override
  Future<List<PickedPhoto>> pickPhotos(
          {int limit = maxPhotosPerSession}) async =>
      _take(limit);
}

/// A fixture file; [discard] keeps it (it is not a temporary copy).
class _FilePhoto implements PickedPhoto {
  _FilePhoto(this.file);

  final File file;

  @override
  Future<Uint8List> readBytes() => file.readAsBytes();

  @override
  Future<void> discard() async {}
}
