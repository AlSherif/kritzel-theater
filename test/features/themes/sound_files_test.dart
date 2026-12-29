// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/look_app.dart';

/// The look's sound files (plan motion-and-sound, Acceptance): each at most 1.5 s and 40 KB
/// with a peak of at most −12 dBFS. `tool/themes/sounds/make_sounds.py` measures the encoded
/// files (decoded again) and writes what it found into `made.json`; this test checks that
/// record against the limits and that it is the record of the committed files (their hashes),
/// and reads each file's length from the file itself.
void main() {
  const dir = 'assets/themes/sounds';
  const maxSeconds = 1.5, maxBytes = 40 * 1024, maxPeakDb = -12.0;

  final made = (jsonDecode(File('$dir/made.json').readAsStringSync())
      as Map<String, Object?>)['sounds'] as Map<String, Object?>;

  /// The length an MPEG-4 file states in its movie header (`mvhd`), seconds.
  double secondsOf(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i + 28 < bytes.length; i++) {
      if (bytes[i] == 0x6D && // m
          bytes[i + 1] == 0x76 && // v
          bytes[i + 2] == 0x68 && // h
          bytes[i + 3] == 0x64) {
        final version = bytes[i + 4];
        // version 0: created, modified, time scale, duration as 32 bits each
        if (version == 0) {
          return data.getUint32(i + 20) / data.getUint32(i + 16);
        }
        return data.getUint64(i + 28) / data.getUint32(i + 24);
      }
    }
    fail('no movie header');
  }

  test('every sound of sounds.json has its measured file, and no file is extra',
      () {
    expect(testSounds.files.values.toSet(),
        {for (final m in made.values) (m as Map<String, Object?>)['file']});
    expect(testSounds.files.keys.map((id) => id.id).toSet(), made.keys.toSet());
    final onDisk = {
      for (final f in Directory(dir).listSync().whereType<File>())
        f.uri.pathSegments.last,
    };
    expect(onDisk, {...testSounds.files.values, 'made.json', 'credits.txt'},
        reason: 'every file in the folder is a named sound, the record or '
            'the credits');
  });

  for (final MapEntry(key: sound, value: m as Map<String, Object?>)
      in made.entries) {
    test('$sound: short, small and quiet', () {
      final bytes = File('$dir/${m['file']}').readAsBytesSync();
      expect(sha256.convert(bytes).toString(), m['sha256'],
          reason: 'made.json measured another file: run make_sounds.py');
      expect(bytes.length, m['bytes']);
      expect(bytes.length, lessThanOrEqualTo(maxBytes));
      // an MPEG-4 audio file
      expect(String.fromCharCodes(bytes.sublist(4, 8)), 'ftyp');
      expect(secondsOf(bytes), lessThanOrEqualTo(maxSeconds));
      expect(m['seconds'] as num, lessThanOrEqualTo(maxSeconds));
      expect(m['seconds'] as num, greaterThan(0.03));
      expect(m['peakDb'] as num, lessThanOrEqualTo(maxPeakDb));
      // quiet, not silent
      expect(m['peakDb'] as num, greaterThan(-30));
    });
  }

  test('the sounds are the project\'s own: the credits say how they are made',
      () {
    final credits = File('$dir/credits.txt').readAsStringSync();
    expect(credits, contains('tool/themes/sounds/make_sounds.py'));
    expect(File('tool/themes/sounds/make_sounds.py').existsSync(), isTrue);
  });
}
