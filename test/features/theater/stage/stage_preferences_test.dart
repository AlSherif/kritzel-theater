// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption_style.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show StageDetail;
import 'package:kritzel_theater/features/theater/stage/data/stage_preferences.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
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
      'the retired effects look is never read; the next write takes it away '
      '(plan effect-looks)', () async {
    const key = StagePreferences.retiredLookKey;
    SharedPreferences.setMockInitialValues({key: 'crayon'});
    final store = await SharedPreferences.getInstance();
    expect(await StagePreferences().weatherLooks(), WeatherLooks.automatic);
    expect(store.containsKey(key), isTrue);
    await StagePreferences().setWeatherLooks(WeatherLooks.off);
    expect(store.containsKey(key), isFalse);
    expect(await StagePreferences().weatherLooks(), WeatherLooks.off);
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

  test(
      'the caption font: as the look by default, a family under '
      'theater.captionFont; a missing or unreadable value is the look\'s',
      () async {
    expect(await StagePreferences().captionFont(), isNull);
    await StagePreferences().setCaptionFont('Schoolbell');
    expect(await StagePreferences().captionFont(), 'Schoolbell');
    final store = await SharedPreferences.getInstance();
    expect(store.getString('theater.captionFont'), 'Schoolbell');
    await StagePreferences().setCaptionFont(null);
    expect(await StagePreferences().captionFont(), isNull);
    expect(store.getString('theater.captionFont'),
        StagePreferences.captionFontAsLook);
    SharedPreferences.setMockInitialValues({'theater.captionFont': ''});
    expect(await StagePreferences().captionFont(), isNull);
    // not a string: as the look
    SharedPreferences.setMockInitialValues({'theater.captionFont': 7});
    expect(await StagePreferences().captionFont(), isNull);
    expect(
        await StagePreferences(() => Future.error(StateError('no store')))
            .captionFont(),
        isNull);
  });

  test(
      'the caption background: soft by default, stored under '
      'theater.captionBackground; an unknown value is soft', () async {
    expect(
        await StagePreferences().captionBackground(), CaptionBackground.soft);
    for (final background in CaptionBackground.values) {
      await StagePreferences().setCaptionBackground(background);
      expect(await StagePreferences().captionBackground(), background);
      final store = await SharedPreferences.getInstance();
      expect(store.getString('theater.captionBackground'), background.name);
    }
    SharedPreferences.setMockInitialValues(
        {'theater.captionBackground': 'glass'});
    expect(
        await StagePreferences().captionBackground(), CaptionBackground.soft);
    expect(
        await StagePreferences(() => Future.error(StateError('no store')))
            .captionBackground(),
        CaptionBackground.soft);
  });
}
