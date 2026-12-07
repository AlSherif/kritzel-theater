// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

StoryScript script({int scenes = 1, int cast = 1}) => StoryScript(
      cast: [
        for (var i = 0; i < cast; i++)
          CastMember(id: 'c$i', figure: FigureRef('f$i'))
      ],
      scenes: [for (var i = 0; i < scenes; i++) Scene(id: 's$i')],
    );

void main() {
  test('a story within the caps has no violations', () {
    expect(checkLimits(script(scenes: 3, cast: 4)), isEmpty);
  });

  test('a story needs at least one scene', () {
    expect(checkLimits(script(scenes: 0)), [LimitViolation.noScenes]);
  });

  test('more than three scenes or four characters break the caps', () {
    expect(
      checkLimits(script(scenes: 4, cast: 5)),
      [LimitViolation.tooManyScenes, LimitViolation.tooManyCharacters],
    );
  });
}
