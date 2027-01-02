// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';

import '../../tool/story_player/lights_bench.dart';

/// The built stage's benches (tool/story_player): the lights' show and the effects of plan
/// effects-round-2, the shadows of plan shadows and the light sources validate (benchShow throws on an invalid
/// script).
void main() {
  test('the bench shows validate', () {
    expect(benchShow().script.scenes, hasLength(6));
    expect(benchShow(round2: true).script.scenes, hasLength(6));
    expect(benchShow(shadows: true).script.scenes, hasLength(6));
    // Plan light-sources-and-shapes: more practicals than six, pitch black, stars.
    expect(benchShow(sources: true).script.scenes, hasLength(4));
    // Plan effect-looks: a case per new renderer and the cap case.
    expect(benchShow(materials: true).script.scenes, hasLength(6));
    // Plan effect-forms: the materials' forms in two shows.
    expect(benchShow(forms: 1).script.scenes, hasLength(6));
    expect(benchShow(forms: 2).script.scenes, hasLength(5));
    expect(sourcesTourShow().script.scenes, hasLength(5));
  });
}
