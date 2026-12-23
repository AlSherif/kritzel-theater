// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';

import '../../../integration_test/fixtures/photo_truth.dart';
import '../../support/test_photos.dart';

/// The device copy of the six device photos' ground truth matches expected.json, region points
/// included (the copy is generated from it; plan replace-real-drawings).
void main() {
  test('integration_test/fixtures/photo_truth.dart matches expected.json', () {
    String describe(List<TruthPhoto> photos) => [
          for (final p in photos)
            '${p.name} ${p.quarterTurns} ${p.fullFrame} ${p.corners} '
                '${[
              for (final a in p.actors)
                '${a.name} ${a.box} ${a.seed} ${a.regions}'
            ]} '
                '${p.background} '
                '${[
              for (final i in p.items) '${i.name} ${i.kind} ${i.box} ${i.seed}'
            ]}'
        ].join('\n');
    final names = {for (final p in photoTruth) p.name};
    expect(names, hasLength(6));
    expect(
        describe(photoTruth),
        describe([
          for (final p in loadTruth())
            if (names.contains(p.name)) p
        ]));
  }, skip: onCommittedPhotos ? false : 'checks the committed set only');
}
