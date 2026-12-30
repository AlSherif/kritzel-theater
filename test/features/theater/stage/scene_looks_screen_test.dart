// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart'
    show lookCatalogProvider, resolveSceneLook;
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/stage_sound.dart';
import '../effects/stage_geometry_test.dart' show screens;
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show AudienceLimits, NightStrength;

import 'scene_looks_test.dart' show catalog, rigDarkness;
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
  bool defined,
  double darkness,
  bool graded,
  Map<String, String> variants,
  bool thunder,
  bool rainbow,
  bool rainbowDrawn,
  double rainbowStrength,
  int rainbowBows,
  int rainbowGlints,
});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Map<int, _Look>> playLooks(WidgetTester tester, Size size,
      {WeatherLooks weatherLooks = WeatherLooks.automatic,
      StoryAudience audience = StoryAudience.adult,
      ValidScript? show}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    TheaterProbe? probe;
    await tester.pumpWidget(ProviderScope(
      overrides: stageSoundOverrides(),
      // A fresh theater for every show of a test.
      key: UniqueKey(),
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TheaterScreen(
          script: show ?? _show(),
          language: 'en-US',
          images: const NoImages(),
          voice: FakeVoice(CallLog()),
          looks: catalog,
          weatherLooks: weatherLooks,
          audience: audience,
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
    expect(
        seen.keys,
        containsAll(
            List.generate((show ?? _show()).script.scenes.length, (i) => i)));
    expect(tester.takeException(), isNull);
    return seen;
  }

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('on a $name the acceptance scenes look distinct',
        (tester) async {
      final looks = await playLooks(tester, size);
      final sunny = looks[0]!, storm = looks[1]!, sunset = looks[2]!;
      final moonlit = looks[3]!, strong = looks[4]!, boring = looks[5]!;
      expect(sunny.defined, isTrue);
      expect(sunny.darkness, 0);
      expect(sunny.graded, isTrue);
      expect(storm.thunder, isTrue);
      expect(storm.variants['lightning'], 'lightning.diagonal');
      expect(sunset.darkness, inExclusiveRange(0.1, 0.6));
      expect(moonlit.darkness, closeTo(rigDarkness('moonlitNight'), 1e-6));
      expect(strong.darkness,
          closeTo(rigDarkness('night', NightStrength.strong), 1e-6));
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

  // The probe's rig (plan light-rig, T6): the rig the scene's look resolves to, once the
  // scene's light has settled.
  testWidgets('the probe shows the rig the scene resolves to', (tester) async {
    tester.view.physicalSize = screens['tablet landscape']!;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final look = SceneLook(time: const LookId('moonlitNight'));
    final show = switch (validateScript(StoryScript(
      cast: const [
        CastMember(
            id: RoleId('fox'), name: 'Fox', figure: FigureRef('fig-fox')),
      ],
      scenes: [
        Scene(
          id: 'moonlit',
          look: look,
          onStage: const [
            Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.85))
          ],
          timeline: const [WaitStep(Duration(seconds: 3))],
        ),
      ],
    ))) {
      ValidScript() && final valid => valid,
      InvalidScript(:final issues) => throw StateError('$issues'),
    };
    TheaterProbe? probe;
    await tester.pumpWidget(ProviderScope(
      overrides: stageSoundOverrides(),
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TheaterScreen(
          script: show,
          language: 'en-US',
          images: const NoImages(),
          voice: FakeVoice(CallLog()),
          looks: catalog,
          onProbe: (p) => probe = p,
        ),
      ),
    ));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final expected = resolveSceneLook(look,
            catalog: catalog, limits: AudienceLimits.youngChildren)
        .rig!;
    expect(probe!.rig.sky, expected.sky);
    expect(probe!.rig.ground, expected.ground);
    expect(probe!.rig.key.arc, expected.key.arc);
    expect(probe!.rig.key.strength, closeTo(expected.key.strength, 1e-9));
    expect(probe!.rig.darkness, closeTo(expected.darkness, 1e-9));
    expect(probe!.suns, isEmpty, reason: 'no sun drawn, none added');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // The child audience's limits (plan audience-setting, T3): a scary variant the script asks
  // for plays its gentle one; grown-ups and teens see it as written.
  ValidScript scaryShow() {
    final script = StoryScript(
      cast: const [
        CastMember(
            id: RoleId('fox'), name: 'Fox', figure: FigureRef('fig-fox')),
      ],
      scenes: [
        for (final (id, variants) in const [
          ('forked', {'lightning': LookId('lightning.forked')}),
          ('stormDefault', <String, LookId>{}),
          ('stormClouds', {'clouds': LookId('clouds.storm')}),
        ])
          Scene(
            id: id,
            look:
                SceneLook(weather: const LookId('stormy'), variants: variants),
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

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets(
        'on a $name a little ones\' story plays the gentle variants, a kids\' '
        'and an adult one as written', (tester) async {
      final little = await playLooks(tester, size,
          audience: StoryAudience.little, show: scaryShow());
      expect(little[0]!.variants['lightning'], 'lightning.sheet');
      expect(little[1]!.variants['lightning'], 'lightning.sheet');
      expect(little[2]!.variants['clouds'], 'clouds.rain');
      expect(little[0]!.thunder, isTrue);

      // A kids' story plays on the normal stage (the owner, 2026-12-27).
      final child = await playLooks(tester, size,
          audience: StoryAudience.child, show: scaryShow());
      expect(child[0]!.variants['lightning'], 'lightning.forked');
      expect(child[1]!.variants['lightning'], 'lightning.diagonal');
      expect(child[2]!.variants['clouds'], 'clouds.storm');

      final adult = await playLooks(tester, size,
          audience: StoryAudience.adult, show: scaryShow());
      expect(adult[0]!.variants['lightning'], 'lightning.forked');
      expect(adult[1]!.variants['lightning'], 'lightning.diagonal');
      expect(adult[2]!.variants['clouds'], 'clouds.storm');

      final teen = await playLooks(tester, size,
          audience: StoryAudience.teen, show: scaryShow());
      expect(teen[0]!.variants['lightning'], 'lightning.forked');
    });
  }

  // A stage set's play-through and the sample show have no story (the owner, 2026-12-27): they
  // play for the family's audience setting, which the app shell wires.
  for (final (name, answer, lightning, soft)
      in <(String, ShowAudience?, String, bool)>[
    ('the port unwired', null, 'lightning.sheet', true),
    (
      'the little ones',
      () async => StoryAudience.little,
      'lightning.sheet',
      true
    ),
    ('kids', () async => StoryAudience.child, 'lightning.forked', false),
    ('grown-ups', () async => StoryAudience.adult, 'lightning.forked', false),
    (
      'an unknown audience',
      () async => const StoryAudience('future'),
      'lightning.sheet',
      true
    ),
    (
      'a setting that cannot be read',
      () async => throw StateError('no preferences'),
      'lightning.sheet',
      true
    ),
  ]) {
    testWidgets(
        'a show without a story plays for the family\'s audience: $name',
        (tester) async {
      tester.view.physicalSize = screens['phone landscape']!;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      TheaterProbe? probe;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...stageSoundOverrides(),
          if (answer != null) showAudienceProvider.overrideWithValue(answer),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TheaterScreen(
            script: scaryShow(),
            language: 'en-US',
            images: const NoImages(),
            voice: FakeVoice(CallLog()),
            looks: catalog,
            onProbe: (p) => probe = p,
          ),
        ),
      ));
      for (var i = 0; i < 40 && probe == null; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(probe!.look.variants['lightning'], lightning);
      expect(probe!.softStage, soft);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets(
      '"Weather looks: off" keeps the storm and the night, not the tints',
      (tester) async {
    final looks = await playLooks(tester, screens['phone landscape']!,
        weatherLooks: WeatherLooks.off);
    expect(looks.values.every((l) => !l.graded), isTrue);
    expect(looks[1]!.thunder, isTrue);
    expect(looks[4]!.darkness,
        closeTo(rigDarkness('night', NightStrength.strong), 1e-6));
  });

  testWidgets(
      'an unreadable definitions file plays the neutral looks and is reported',
      (tester) async {
    // One stage mode (review F6): the show plays the empty catalog's neutral looks.
    tester.view.physicalSize = screens['phone landscape']!;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final reported = <FlutterErrorDetails>[];
    final onError = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = onError);
    TheaterProbe? probe;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...stageSoundOverrides(),
        lookCatalogProvider
            .overrideWith((ref) => Future.error(StateError('unreadable'))),
      ],
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TheaterScreen(
          script: _show(),
          language: 'en-US',
          images: const NoImages(),
          voice: FakeVoice(CallLog()),
          weatherLooks: WeatherLooks.automatic,
          onProbe: (p) => probe = p,
        ),
      ),
    ));
    for (var i = 0; i < 40 && probe?.sceneIndex == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    FlutterError.onError = onError;
    expect(probe?.sceneIndex, 0);
    final look = probe!.look;
    expect(look.defined, isFalse);
    expect(look.darkness, 0);
    expect(look.thunder, isFalse);
    expect(reported.map((d) => d.context?.toDescription()),
        contains('while reading the look definitions'));
    // Close the show so its timers end with the test.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
