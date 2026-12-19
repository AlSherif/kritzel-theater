// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// The own voice's rendered lines on this device: `<app cache>/theater/voice-clips/`, one WAV per
/// line, named by a hash of what decides its sound (pack and version, phonemes, length scale,
/// pitch), so the text itself appears nowhere. At most [maxBytes]; the least recently used clips
/// go first. Never exported, never logged; the system may clear it like any cache.
class ClipCache {
  ClipCache(this.directory, {this.maxBytes = 50 * 1024 * 1024});

  final Directory directory;
  final int maxBytes;

  /// The file name for a line rendered with these settings.
  static String key({
    required String pack,
    required int version,
    required String phonemes,
    required double lengthScale,
    required double pitch,
  }) {
    final source = [
      pack,
      '$version',
      phonemes,
      lengthScale.toStringAsFixed(4),
      pitch.toStringAsFixed(4),
    ].join('\u0000');
    return '${sha256.convert(utf8.encode(source))}.wav';
  }

  File file(String key) => File('${directory.path}/$key');

  /// The cached clip for [key], marked as just used; null when there is none.
  File? hit(String key) {
    final cached = file(key);
    if (!cached.existsSync()) return null;
    try {
      cached.setLastModifiedSync(DateTime.now());
    } on FileSystemException {
      // Still usable; it only ages sooner.
    }
    return cached;
  }

  /// Stores [bytes] as [key] and trims the cache to [maxBytes].
  File put(String key, List<int> bytes) {
    directory.createSync(recursive: true);
    final target = file(key);
    final temp = File('${target.path}.part');
    temp.writeAsBytesSync(bytes, flush: true);
    temp.renameSync(target.path);
    trim(keep: target.path);
    return target;
  }

  /// Deletes the least recently used clips until the cache fits [maxBytes] (never [keep]).
  void trim({String? keep}) {
    if (!directory.existsSync()) return;
    final files = [
      for (final entity in directory.listSync())
        if (entity is File) (entity, entity.statSync()),
    ]..sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    var total = files.fold(0, (sum, f) => sum + f.$2.size);
    for (final (file, stat) in files) {
      if (total <= maxBytes) break;
      if (file.path == keep) continue;
      try {
        file.deleteSync();
        total -= stat.size;
      } on FileSystemException {
        // In use or gone: try the next one.
      }
    }
  }

  /// Deletes every clip ("Delete all data").
  void clear() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  }
}
