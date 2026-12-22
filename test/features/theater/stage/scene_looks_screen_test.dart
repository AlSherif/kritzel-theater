// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../effects/stage_geometry_test.dart' show screens;
import 'scene_looks_test.dart' show catalog;
import 'theater_fakes.dart';
import 'theater_screen_test.dart' show NoImages;

/// The acceptance scenes of plan scene-looks on the theater screen at phone and tablet sizes:
/// a sunny summer day, a stormy autumn scene with the diagonal lightning, a sunset, a moonlit
/// night, a strong night and an "unbearably boring" scene, each distinct in its probe values.

final _scenes = <(String, SceneLook)>[
  (
    'sunnySummer',
    SceneLook(weather: LookId('sunny'), season: LookId('summer'))
  ),
  (
    'stormyAutumn',
    SceneLook(weather: LookId('stormy'), season: LookId('autumn'))
  ),
  ('sunset', SceneLook(time: LookId('sunset'))),
  ('moonlit', SceneLook(time: LookId('moonlitNight'))),
  (
    'strongNight',
    SceneLook(time: LookIds.night, nightStrength: TimeStrength.strong)
  ),
  ('boring', SceneLook(weather: LookId('stormy'), mood: LookId('boring'))),
];

ValidScript _show() {
  final script = StoryScript(
    cast: const [
      CastMember(id: RoleId('fox'), name: 'Fox', figure: FigureRef('fig-fox')),
    ],
    scenes: [
      for (final (id, look) in _scenes)
        Scene(
          id: id,
          look: look,
          onStage: const [
            Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.85))
          ],
          timeline: const [WaitStep(Duration(milliseconds: 600))],
        ),
    ],
  );
  return switch (validateScript(script)) {
    ValidScript() && final valid => valid,
    InvalidScript(:final issues) => throw StateError('$issues'),
  };
}

typedef _Look = ({
  bool active,
  double darkness,
  bool graded,
  Map<String, String> variants,
  bool thunder,
  bool rainbow,
});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Map<int, _Look>> playLooks(WidgetTester tester, Size size,
      {WeatherLooks weatherLooks = WeatherLooks.automatic}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    TheaterProbe? probe;
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TheaterScreen(
          script: _show(),
          language: 'en-US',
          images: const NoImages(),
          voice: FakeVoice(CallLog()),
          looks: catalog,
          weatherLooks: weatherLooks,
          onProbe: (p) => probe = p,
        ),
      ),
    ));
    final seen = <int, _Look>{};
    for (var i = 0; i < 400 && probe?.activity != StageActivity.closing; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final index = probe?.sceneIndex;
      // The scene index moves on before the cut under the cover starts the new look: the
      // last frame of each scene holds its look.
      if (index != null) seen[index] = probe!.look;
    }
    expect(seen.keys, containsAll(List.generate(_scenes.length, (i) => i)));
    expect(tester.takeException(), isNull);
    return seen;
  }

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('on a $name the acceptance scenes look distinct',
        (tester) async {
      final looks = await playLooks(tester, size);
      final sunny = looks[0]!, storm = looks[1]!, sunset = looks[2]!;
      final moonlit = looks[3]!, strong = looks[4]!, boring = looks[5]!;
      expect(sunny.active, isTrue);
      expect(sunny.darkness, 0);
      expect(sunny.graded, isTrue);
      expect(storm.thunder, isTrue);
      expect(storm.variants['lightning'], 'lightning.diagonal');
      expect(sunset.darkness, closeTo(0.78 * 0.24, 1e-6));
      expect(moonlit.darkness, closeTo(0.702, 1e-6));
      expect(strong.darkness, closeTo(0.88, 1e-6));
      expect(boring.variants['lightning'], 'lightning.lame');
      expect(boring.variants['clouds'], 'clouds.plainGrey');
      // No two scenes alike.
      final keys = {
        for (final l in looks.values)
          '${l.darkness.toStringAsFixed(3)} ${l.graded} ${l.thunder} '
              '${(l.variants.entries.toList()..sort((a, b) => a.key.compareTo(b.key))).join()}'
      };
      expect(keys, hasLength(_scenes.length));
    });
  }

  testWidgets(
      '"Weather looks: off" keeps the storm and the night, not the tints',
      (tester) async {
    final looks = await playLooks(tester, screens['phone landscape']!,
        weatherLooks: WeatherLooks.off);
    expect(looks.values.every((l) => !l.graded), isTrue);
    expect(looks[1]!.thunder, isTrue);
    expect(looks[4]!.darkness, closeTo(0.88, 1e-6));
  });
}
