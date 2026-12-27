// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/stage/data/stage_preferences.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/stories/stories.dart' show StoryStyle;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults to glow and the caption band', () async {
    final preferences = StagePreferences();
    expect(await preferences.cueStyle(), SpeakerCueStyle.glow);
    expect(await preferences.captionStyle(), CaptionStyle.band);
  });

  test('stores both styles under theater keys', () async {
    await StagePreferences().setCueStyle(SpeakerCueStyle.spotlight);
    await StagePreferences().setCaptionStyle(CaptionStyle.bubble);

    final again = StagePreferences();
    expect(await again.cueStyle(), SpeakerCueStyle.spotlight);
    expect(await again.captionStyle(), CaptionStyle.bubble);
    final store = await SharedPreferences.getInstance();
    expect(store.getString('theater.cue'), 'spotlight');
    expect(store.getString('theater.caption'), 'bubble');
  });

  test('an unknown stored value gives the default', () async {
    SharedPreferences.setMockInitialValues(
        {'theater.cue': 'sparkle', 'theater.caption': 'marquee'});
    final preferences = StagePreferences();
    expect(await preferences.cueStyle(), SpeakerCueStyle.glow);
    expect(await preferences.captionStyle(), CaptionStyle.band);
  });

  test('reads never fail when the store is unavailable', () async {
    final preferences =
        StagePreferences(() => Future.error(StateError('no store')));
    expect(await preferences.cueStyle(), SpeakerCueStyle.glow);
    expect(await preferences.captionStyle(), CaptionStyle.band);
  });

  test(
      'the effects look: automatic by default, stored under theater.effectsLook',
      () async {
    expect(await StagePreferences().effectsLook(), EffectsLook.automatic);
    await StagePreferences().setEffectsLook(EffectsLook.crayon);
    expect(await StagePreferences().effectsLook(), EffectsLook.crayon);
    final store = await SharedPreferences.getInstance();
    expect(store.getString('theater.effectsLook'), 'crayon');
    SharedPreferences.setMockInitialValues({'theater.effectsLook': 'oil'});
    expect(await StagePreferences().effectsLook(), EffectsLook.automatic);
    expect(
        await StagePreferences(() => Future.error(StateError('no store')))
            .effectsLook(),
        EffectsLook.automatic);
  });

  test(
      'the effective style: the story\'s unless the look says otherwise '
      '(plan script-author, Decision 14)', () {
    for (final story in StoryStyle.values) {
      expect(EffectsLook.automatic.styleFor(story), story);
      expect(EffectsLook.paper.styleFor(story), StoryStyle.paper);
      expect(EffectsLook.crayon.styleFor(story), StoryStyle.crayon);
    }
  });

  test(
      'the measured detail level: none at first, kept with its version and '
      'good shows; an unknown level reads as none (plan lit-figures-and-shadows)',
      () async {
    final first = await StagePreferences().detail();
    expect(first.level, isNull);
    expect(first.version, isNull);
    expect(first.goodShows, 0);
    await StagePreferences()
        .setDetail(StageDetail.lean, version: '0.1.0+1', goodShows: 2);
    final kept = await StagePreferences().detail();
    expect(kept.level, StageDetail.lean);
    expect(kept.version, '0.1.0+1');
    expect(kept.goodShows, 2);
    final store = await SharedPreferences.getInstance();
    expect(store.getString('theater.stage.detail'), 'lean');
    expect(store.getString('theater.stage.detail.version'), '0.1.0+1');
    expect(store.getInt('theater.stage.detail.goodShows'), 2);
    SharedPreferences.setMockInitialValues({'theater.stage.detail': 'ultra'});
    expect((await StagePreferences().detail()).level, isNull);
    final none =
        await StagePreferences(() => Future.error(StateError('no store')))
            .detail();
    expect(none.level, isNull);
    expect(none.goodShows, 0);
  });
}
