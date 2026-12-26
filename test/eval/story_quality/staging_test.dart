// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'staging.dart';
import 'story_text.dart';

// The staging screen (plan quality-harness, T1, revision 2) on small scripts built here: what
// counts as a light change that follows the plot, when an effect is a repeat smell, what an
// unknown id is. The committed stories' staging numbers are in the signals test's fixture.

const _cast = [
  CastMember(id: RoleId('hund'), name: 'Hund', figure: FigureRef('f1')),
];
const _onStage = [Placement(role: RoleId('hund'), at: StagePoint(0.3, 0.8))];
SayStep _say(String text) => SayStep(const RoleSpeaker(RoleId('hund')), text);

// A scene without a look stays `neutral` here, as these tests were written: since plan light-rig
// `SceneLook()`'s weather is `clear`, which the signals count as a weather (for the story-quality
// batch to decide whether the default `clear` should count).
Scene _scene(int i, List<TimelineStep> timeline, {SceneLook? look}) => Scene(
    id: 's$i',
    onStage: _onStage,
    look: look ?? SceneLook(weather: LookIds.neutralWeather),
    timeline: timeline);

StoryFile _story(List<Scene> scenes) =>
    StoryFile('built', 'Built', 'de', StoryScript(cast: _cast, scenes: scenes));

const _rain = StageEffectStep(EffectId('weather:rain'));

void main() {
  test('a story with rain in every scene is flagged', () {
    final staging = stagingOf(_story([
      _scene(1, [_rain, _say('Es regnet.')]),
      _scene(2, [_rain, _say('Es regnet noch.')]),
      _scene(3, [
        _rain,
        const StageEffectStep(EffectId('weather:wind')),
        _say('Immer noch.'),
      ]),
    ]));
    expect(staging.inEveryScene, ['weather:rain']);
    expect(staging.overHalf, 'weather:rain');
    expect(staging.repeatSmell, isTrue);
    expect(staging.effects, {'weather:rain': 3, 'weather:wind': 1});
    expect(staging.byCategory, {'weather': 4});
  });

  test('rain in two of three scenes, or in both of two, is no smell', () {
    final twoOfThree = stagingOf(_story([
      _scene(1, [_rain, _say('Regen.')]),
      _scene(2, [
        const StageEffectStep(EffectId('weather:wind')),
        const StageEffectStep(EffectId('magic:sparkle')),
        _say('Wind.'),
      ]),
      _scene(3, [_rain, _say('Regen.')]),
    ]));
    expect(twoOfThree.repeatSmell, isFalse);
    final bothOfTwo = stagingOf(_story([
      _scene(1, [_rain, _say('Regen.')]),
      _scene(2, [_rain, _say('Regen.')]),
    ]));
    // Two scenes are too few for "every scene", two effects too few for "more than half".
    expect(bothOfTwo.repeatSmell, isFalse);
  });

  test('one effect making up more than half of a story\'s effects is flagged',
      () {
    final staging = stagingOf(_story([
      _scene(1, [
        const FigureEffectStep(RoleId('hund'), EffectId('figure:hop')),
        _say('Hopp.'),
        const FigureEffectStep(RoleId('hund'), EffectId('figure:hop')),
        _say('Hopp.'),
        const FigureEffectStep(RoleId('hund'), EffectId('figure:bow')),
      ]),
    ]));
    expect(staging.inEveryScene, isEmpty);
    expect(staging.overHalf, 'figure:hop');
    expect(staging.repeatSmell, isTrue);
  });

  test('a light step inside a scene counts, the scene\'s own look doesn\'t',
      () {
    final staging = stagingOf(_story([
      _scene(1, [_say('Nacht.')],
          look: SceneLook(weather: LookIds.rainy, time: LookIds.night)),
      _scene(2, [
        _say('Es wird hell.'),
        const LookStep(time: LookIds.day),
        const GlowStep(RoleTarget(RoleId('hund'))),
        const LookStep(), // changes nothing
        const StageEffectStep(EffectIds.nightToDay),
        _say('Morgen.'),
      ]),
    ]));
    expect(staging.scenes, 2);
    expect(staging.scenesWithWeather, 1);
    expect(staging.scenesWithTime, 1);
    expect(staging.scenesWithWeatherOrTime, 1);
    expect(staging.weathers, {'rainy'});
    expect(staging.times, {'night'});
    expect(staging.lookSteps, 1);
    expect(staging.lightSteps, 1);
    expect(staging.lightEffects, 1);
    expect(staging.lightChanges, 3);
  });

  test('an id that resolves counts as its definition, an unknown one is listed',
      () {
    final staging = stagingOf(_story([
      _scene(
          1,
          [
            // A deeper id than the theater defines plays its nearest definition.
            const StageEffectStep(EffectId('weather:rain:sideways-purple')),
            const StageEffectStep(EffectId('volcano:erupts')),
            _say('Oh.'),
          ],
          look: SceneLook(weather: const LookId('meteorShower'))),
    ]));
    expect(staging.effects.keys, contains('volcano:erupts'));
    expect(staging.effects.keys.where((id) => id.startsWith('weather:rain')),
        hasLength(1));
    expect(staging.unknownIds, containsAll(['volcano:erupts', 'meteorShower']));
    expect(staging.unreadWords, isNotEmpty);
  });

  test('the six staging signals of a set', () {
    final plain = _story([
      _scene(1, [_say('Eins.'), _say('Zwei.')]),
    ]);
    final staged = _story([
      _scene(
          1,
          [
            _rain,
            _say('Regen.'),
            const LookStep(time: LookIds.night),
            _say('Nacht.'),
          ],
          look: SceneLook(weather: LookIds.cloudy)),
    ]);
    final set = StagingSignals([stagingOf(plain), stagingOf(staged)]);
    expect(set.scenesWithWeatherOrTime, 0.5);
    expect(set.lightChangesPerStory, 0.5);
    expect(set.distinctEffectsPerStory, 0.5);
    expect(set.withoutRepeatSmell, 1);
    expect(set.linesWithAction, 0.5);
    expect(set.withoutUnknownId, 1);
    expect(set.toJson()['propsAndPieces'], 'not yet');
    expect(set.effects['weather:rain'], (stories: 1, uses: 1));
  });
}
