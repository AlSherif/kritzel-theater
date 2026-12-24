// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';

import '../../tool/story_player/lights_bench.dart';

/// The built stage's benches (tool/story_player): the lights' show and the effects of plan
/// effects-round-2 validate (benchShow throws on an invalid script).
void main() {
  test('both bench shows validate', () {
    expect(benchShow().script.scenes, hasLength(6));
    expect(benchShow(round2: true).script.scenes, hasLength(6));
  });
}
