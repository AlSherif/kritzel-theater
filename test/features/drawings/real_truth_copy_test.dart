// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';

import '../../../integration_test/fixtures/real_truth.dart';
import '../../support/test_photos.dart';

/// The device copy of the real photos' ground truth matches expected.json, region points included
/// (the copy is generated from it; plan cut-out-fix regenerated it with the points).
void main() {
  test('integration_test/fixtures/real_truth.dart matches expected.json', () {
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
    expect(describe(realTruth), describe(loadTruth()));
  });
}
