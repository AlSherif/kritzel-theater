// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption_style.dart';
import 'package:kritzel_theater/features/theater/stage/data/stage_preferences.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:flame/game.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show AudienceLimits, EffectKind;
import 'package:kritzel_theater/features/theater/looks/looks.dart'
    show lookCatalogProvider;
import 'package:kritzel_theater/features/theater/stage/presentation/stage_preview.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/finding.dart';
import '../../../support/look_app.dart';
import 'scene_looks_test.dart' show catalog;

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

/// The stage settings ("Stage"): speaker cue and caption style with a live preview.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpScreen(WidgetTester tester,
      {required Size size,
      Locale locale = const Locale('en'),
      String preset = 'kids',
      double textScale = 1,
      StageDress? dress}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(scopedLookApp(
      locale: locale,
      preset: preset,
      textScale: textScale,
      overrides: [
        lookCatalogProvider.overrideWith((ref) async => catalog),
        if (dress != null) stageDressProvider.overrideWithValue(dress),
      ],
      home: const StageSettingsScreen(livePreview: false),
    ));
    await tester.pumpAndSettle();
  }

  for (final (size, label) in sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'cue and caption tiles save at once and update the preview on a '
          '$label (${locale.languageCode})', (tester) async {
        await pumpScreen(tester, size: size, locale: locale);
        final l10n = lookupAppLocalizations(locale);
        expect(saying(l10n.settingsStage), findsOneWidget);
        expect(find.text(l10n.speakerCueTitle), findsOneWidget);
        expect(find.byType(AppBar), findsNothing);
        // Stage only: no voice settings here.
        expect(find.byKey(const ValueKey('tempo')), findsNothing);
        StagePreview preview() =>
            tester.widget<StagePreview>(find.byType(StagePreview));
        expect(preview().cueStyle, SpeakerCueStyle.glow);
        expect(preview().captionStyle, CaptionStyle.band);

        // Side by side on wide screens, one column on a phone in portrait.
        final tiles = tester.getRect(find.byKey(const ValueKey('cue-glow')));
        final stage = tester.getRect(find.byType(StagePreview));
        if (size.width < 600) {
          expect(stage.top, greaterThan(tiles.bottom));
        } else {
          expect(stage.left, greaterThan(tiles.right));
        }

        for (final style in SpeakerCueStyle.values) {
          final tile = find.byKey(ValueKey('cue-${style.name}'));
          await tester.ensureVisible(tile);
          expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
          // A one-word label stays one line, whole, inside its tile (U14: "Scheinwerfer").
          final label = find.descendant(of: tile, matching: find.byType(Text));
          final paragraph = tester.renderObject<RenderParagraph>(label);
          final text = paragraph.text.toPlainText();
          if (!text.contains(' ')) {
            expect(paragraph.didExceedMaxLines, isFalse, reason: text);
            final style = paragraph.text.style!;
            expect(paragraph.size.height,
                lessThan(style.fontSize! * style.height! * 1.5),
                reason: '$text is one line');
            final shown = tester.getRect(label);
            final room = tester.getRect(tile);
            expect(shown.left >= room.left && shown.right <= room.right, isTrue,
                reason: '$text: $shown in $room');
          }
          await tester.tap(tile);
          await tester.pumpAndSettle();
          expect(preview().cueStyle, style);
          expect(await StagePreferences().cueStyle(), style);
        }
        await tester
            .ensureVisible(find.byKey(const ValueKey('caption-bubble')));
        await tester.tap(find.byKey(const ValueKey('caption-bubble')));
        await tester.pumpAndSettle();
        expect(preview().captionStyle, CaptionStyle.bubble);
        expect(await StagePreferences().captionStyle(), CaptionStyle.bubble);

        // The effects look (plan script-author, Decision 14): as the story says by default.
        expect(find.text(l10n.effectsLookTitle), findsOneWidget);
        Semantics tileOf(EffectsLook look) => tester.widget<Semantics>(find
            .descendant(
                of: find.byKey(ValueKey('effectsLook-${look.name}')),
                matching: find.byType(Semantics))
            .first);
        expect(tileOf(EffectsLook.automatic).properties.selected, isTrue);
        for (final look in EffectsLook.values.reversed) {
          final tile = find.byKey(ValueKey('effectsLook-${look.name}'));
          await tester.ensureVisible(tile);
          expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
          expect(tester.getRect(tile).right, lessThanOrEqualTo(size.width));
          await tester.tap(tile);
          await tester.pumpAndSettle();
          expect(tileOf(look).properties.selected, isTrue);
          expect(await StagePreferences().effectsLook(), look);
        }

        // The weather looks (plan scene-looks, Decision 6): as the story says by default; off
        // reaches the preview at once.
        expect(find.text(l10n.weatherLooksTitle), findsOneWidget);
        expect(find.text(l10n.weatherLooksHint), findsOneWidget);
        Semantics weatherTile(WeatherLooks looks) =>
            tester.widget<Semantics>(find
                .descendant(
                    of: find.byKey(ValueKey('weatherLooks-${looks.name}')),
                    matching: find.byType(Semantics))
                .first);
        expect(weatherTile(WeatherLooks.automatic).properties.selected, isTrue);
        expect(preview().weatherLooks, WeatherLooks.automatic);
        for (final looks in WeatherLooks.values.reversed) {
          final tile = find.byKey(ValueKey('weatherLooks-${looks.name}'));
          await tester.ensureVisible(tile);
          expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
          expect(tester.getRect(tile).right, lessThanOrEqualTo(size.width));
          await tester.tap(tile);
          await tester.pumpAndSettle();
          expect(weatherTile(looks).properties.selected, isTrue);
          expect(preview().weatherLooks, looks);
          expect(await StagePreferences().weatherLooks(), looks);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('shows the saved stage choices', (tester) async {
    SharedPreferences.setMockInitialValues({
      'theater.cue': 'hop',
      'theater.caption': 'bubble',
      'theater.effectsLook': 'paper',
      'theater.weatherLooks': 'off',
    });
    await pumpScreen(tester, size: const Size(844, 390));
    final paper = find.descendant(
        of: find.byKey(const ValueKey('effectsLook-paper')),
        matching: find.byType(Semantics));
    expect(tester.widget<Semantics>(paper.first).properties.selected, isTrue);
    final preview = tester.widget<StagePreview>(find.byType(StagePreview));
    expect(preview.cueStyle, SpeakerCueStyle.hop);
    expect(preview.captionStyle, CaptionStyle.bubble);
    expect(preview.weatherLooks, WeatherLooks.off);
  });

  testWidgets(
      'the preview plays a rainy autumn look; "Weather looks: off" takes its tints, not its rain',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget preview(WeatherLooks looks) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Center(
            child: SizedBox(
              width: 480,
              child: StagePreview(
                  cueStyle: SpeakerCueStyle.glow,
                  captionStyle: CaptionStyle.band,
                  weatherLooks: looks,
                  looks: () async => catalog),
            ),
          ),
        );
    TheaterGame game() => tester
        .widget<GameWidget<TheaterGame>>(find.byType(GameWidget<TheaterGame>))
        .game!;
    await tester.pumpWidget(preview(WeatherLooks.automatic));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(game().stageLook.graded, isTrue);
    expect(game().stageLook.rain, isNotNull);
    expect(game().effects.playing, contains(EffectKind.rain));
    // No story: the young children's limits (review G1).
    expect(game().looks.limits, same(AudienceLimits.youngChildren));
    await tester.pumpWidget(preview(WeatherLooks.off));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(game().stageLook.graded, isFalse);
    expect(game().grade.air.tint, 0);
    expect(game().effects.playing, contains(EffectKind.rain));
    expect(game().looks.limits, same(AudienceLimits.youngChildren));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the live preview takes turns speaking with the chosen cue',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Center(
        child: SizedBox(
          width: 480,
          child: StagePreview(
              cueStyle: SpeakerCueStyle.glow,
              captionStyle: CaptionStyle.bubble,
              looks: () async => catalog),
        ),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
        find.text('Hello! Who are you?', findRichText: true), findsOneWidget);
    expect(find.byKey(const ValueKey('speechBubble')), findsOneWidget);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.textContaining("I'm the owl.", findRichText: true),
        findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
