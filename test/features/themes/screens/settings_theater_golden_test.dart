// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/settings_screen.dart';
import 'package:kritzel_theater/app/stage_dress.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/consent_store.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/model_settings.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/model_slot_tile.dart'
    show aiModelsProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/free_models.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption_style.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart' as looks
    show lookCatalogProvider;
import 'package:kritzel_theater/features/theater/captions/presentation/caption_overlay.dart';
import 'package:kritzel_theater/features/theater/captions/presentation/caption_facts.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../tool/themes_gallery/made_up.dart';
import '../../../support/parent_gate.dart';
import '../../theater/stage/scene_looks_test.dart' show catalog;
import 'screen_golden.dart';

/// The goldens of the settings and of what lies around the stage (plan
/// design-settings-theater): the hub, the stage and the AI settings in the parents' area's
/// look, the parent gate over a family's look, the captions of the app's stage dress over
/// made-up scenes, and the frame's pieces. Made-up content only.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final settingsOverrides = [
    aiConnectionProvider.overrideWith(_Disconnected.new),
    aiModelsProvider.overrideWith((ref) async => const <AiModelInfo>[]),
    consentStoreProvider
        .overrideWithValue(ConsentStore(provider: 'openrouter-own')),
    modelSettingsProvider.overrideWithValue(ModelSettings(
        defaults: () async => '{"vision": "made-up/vision", '
            '"story": "made-up/story", "writer": "made-up/writer"}')),
    aiAllowsFreeModelsProvider.overrideWith((ref) async => true),
    looks.lookCatalogProvider.overrideWith((ref) async => catalog),
  ];

  for (final (name, size) in const [
    ('phone', screenPhone),
    ('phone_landscape', screenPhoneLandscape),
    ('tablet', screenTablet),
  ]) {
    testWidgets('the settings hub, $name', (tester) async {
      await pumpScreen(tester,
          size: size,
          home: const SettingsScreen(),
          overrides: settingsOverrides);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settingsAi')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_settings_$name');
    });
  }

  for (final (name, size) in const [
    ('phone', screenPhone),
    ('tablet', screenTablet),
  ]) {
    testWidgets('the stage settings, $name', (tester) async {
      await pumpScreen(tester,
          size: size,
          preset: 'teens',
          locale: const Locale('de'),
          home: const StageSettingsScreen(livePreview: false),
          overrides: [...settingsOverrides, ...stageDressOverrides()]);
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('captionBackground-soft')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_stage_settings_$name');
    });

    testWidgets('the AI settings, $name', (tester) async {
      await pumpScreen(tester,
          size: size,
          home: const AiSettingsScreen(),
          overrides: settingsOverrides);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('aiConnect')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_ai_settings_$name');
    });
  }

  for (final (name, size, preset, scale) in const [
    ('kids_phone', screenPhone, 'kids', 1.0),
    ('kids_phone_landscape', screenPhoneLandscape, 'kids', 1.0),
    ('teens_phone_landscape_scale2', screenPhoneLandscape, 'teens', 2.0),
    ('little_tablet', screenTablet, 'little', 1.0),
  ]) {
    testWidgets('the parent gate, $name', (tester) async {
      await pumpScreen(tester,
          size: size,
          preset: preset,
          textScale: scale,
          locale: const Locale('de'),
          home: Builder(
            builder: (context) => PaperScreen(
              title: 'Bibliothek',
              screenId: 'goldenGate',
              body: Center(
                child: KritzelButton(
                  key: const ValueKey('open'),
                  label: 'Löschen',
                  icon: KIcons.delete,
                  // the dialog as `confirmByParent` opens it, with a known question (the
                  // golden is written in one run and compared in another)
                  onPressed: () => Theme.of(context)
                      .extension<ParentGateLook>()!
                      .show(
                          context,
                          (_) => ParentGateDialog(
                              action: 'Dieses Bild löschen?',
                              detail:
                                  'Die Figur „Mia“ spielt in 2 Geschichten mit.',
                              random: math.Random(7))),
                ),
              ),
            ),
          ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final state =
          tester.state<ParentGateDialogState>(find.byType(ParentGateDialog));
      expect(state.question, isNotNull);
      // one digit typed, so the answer field shows a number
      // (at a large text size the paper scrolls on a phone held sideways)
      await tester
          .ensureVisible(find.byKey(const ValueKey('parentGateDigit1')));
      await tester.tap(find.byKey(const ValueKey('parentGateDigit1')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectScreenGolden(tester, 'screen_parent_gate_$name');
      await passParentGate(tester);
    });
  }

  // Captions of the app's stage dress: a subtitle (upper row) and a bubble (lower row) over
  // a bright, a busy, a night and a pitch-black made-up scene.
  for (final preset in const ['little', 'kids', 'teens', 'grown']) {
    for (final background in const [
      CaptionBackground.soft,
      CaptionBackground.textOnly
    ]) {
      testWidgets('captions, $preset, ${background.name}, phone',
          (tester) async {
        await pumpScreen(tester,
            size: const Size(4 * 480, 2 * 270),
            preset: preset,
            home: ColoredBox(
              color: Colors.black,
              child: Column(children: [
                for (final style in CaptionStyle.values)
                  Row(children: [
                    for (final scene in _Scene.values)
                      SizedBox(
                        width: 480,
                        height: 270,
                        child: _CaptionCell(
                            scene: scene, style: style, background: background),
                      ),
                  ]),
              ]),
            ));
        await tester.pump();
        await tester.pump();
        expect(find.byKey(const ValueKey('captionText')), findsNWidgets(8));
        expect(tester.takeException(), isNull);
        await expectScreenGolden(
            tester, 'screen_captions_${preset}_${background.name}_phone');
      });
    }

    // On a tablet the stage leaves a black frame: the subtitle of a 4:3 picture hangs in it.
    testWidgets('captions, $preset, tablet', (tester) async {
      await pumpScreen(tester,
          size: const Size(1180, 820),
          preset: preset,
          locale: const Locale('de'),
          home: const ColoredBox(
            color: Colors.black,
            child: _CaptionCell(
                scene: _Scene.bright,
                style: CaptionStyle.band,
                background: CaptionBackground.soft,
                picture: 4 / 3,
                text: 'Kommst du mit mir über die große Wiese zum Teich?'),
          ));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('captionText')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_captions_${preset}_tablet');
    });

    testWidgets('the frame\'s pieces, $preset', (tester) async {
      const dress = LookStageDress();
      await pumpScreen(tester,
          size: screenPhoneLandscape,
          preset: preset,
          home: ColoredBox(
            color: Colors.black,
            child: Builder(
              builder: (context) => Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        dress.frameMark(context,
                            mark: StageMark.replay,
                            label: 'Play again',
                            onPressed: () {}),
                        dress.frameMark(context,
                            mark: StageMark.close,
                            label: 'Close',
                            onPressed: () {}),
                      ],
                    ),
                    const Spacer(),
                    Center(
                      child: dress.frameNote(context,
                          mark: StageMark.turnDevice,
                          text: 'Turn the device: the stage is bigger '
                              'sideways.'),
                    ),
                    const Spacer(),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        dress.endAction(context,
                            label: 'Play again',
                            icon: Icons.replay,
                            primary: true,
                            onPressed: () {}),
                        dress.endAction(context,
                            label: 'Edit',
                            icon: Icons.edit,
                            mark: KIcons.edit,
                            primary: false,
                            onPressed: () {}),
                        dress.endAction(context,
                            label: 'Made together',
                            icon: Icons.account_tree_outlined,
                            mark: KIcons.madeTogether,
                            primary: false,
                            onPressed: () {}),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await expectScreenGolden(tester, 'screen_stage_frame_$preset');
    });
  }
}

class _Disconnected extends AiConnectionNotifier {
  @override
  Future<AiConnectionState> build() async => const AiDisconnected();
}

/// The made-up scenes a caption is checked over.
enum _Scene {
  bright(CaptionLight.day),
  busy(CaptionLight.day),
  night(CaptionLight.night),
  pitchBlack(CaptionLight.night);

  const _Scene(this.tone);
  final CaptionLight tone;
}

/// One stage with a made-up scene and the caption overlay in the app's dress over it.
class _CaptionCell extends StatefulWidget {
  const _CaptionCell({
    required this.scene,
    required this.style,
    required this.background,
    this.picture = 16 / 9,
    this.text = 'Will you come with me across the big meadow?',
  });

  final _Scene scene;
  final CaptionStyle style;
  final CaptionBackground background;

  /// The picture's width by its height (the stage's opening).
  final double picture;
  final String text;

  @override
  State<_CaptionCell> createState() => _CaptionCellState();
}

class _CaptionCellState extends State<_CaptionCell> {
  static const _speaker = Rect.fromLTWH(980, 360, 300, 460);
  late final _line = Caption(
      speakerName: 'Mia',
      role: const RoleId('mia'),
      text: widget.text,
      length: const Duration(seconds: 4));
  late final _caption = ValueNotifier<Caption?>(_line);
  late final ValueNotifier<CaptionFacts> _facts;

  @override
  void initState() {
    super.initState();
    final width = math.min(1600.0, 900 * widget.picture);
    _facts = ValueNotifier(CaptionFacts(
      line: _line,
      tone: widget.scene.tone,
      opening: Rect.fromLTWH((1600 - width) / 2, 0, width, 900),
      speaker: _speaker,
      figures: const [_speaker],
      mouth: _speaker.topCenter.translate(0, 190),
    ));
  }

  @override
  void dispose() {
    _caption.dispose();
    _facts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final stage = StageGeometry.stageBox(box.biggest);
        return Stack(children: [
          Positioned.fromRect(
            rect: stage,
            child: CustomPaint(
                painter: _ScenePainter(widget.scene, widget.picture, _speaker)),
          ),
          Positioned.fill(
            child: CaptionOverlay(
              caption: _caption,
              stageBox: stage,
              style: widget.style,
              background: widget.background,
              facts: _facts,
              dress: const LookStageDress(),
            ),
          ),
        ]);
      });
}

/// A made-up scene, painted by code: sky and meadow, a busy pattern, a night or nothing but
/// black, with the made-up figure where the speaker stands.
class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scene, this.picture, this.speaker);

  final _Scene scene;
  final double picture;
  final Rect speaker;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.height / 900;
    final width = math.min(size.width, size.height * picture);
    final area = Rect.fromLTWH((size.width - width) / 2, 0, width, size.height);
    canvas.save();
    canvas.clipRect(area);
    switch (scene) {
      case _Scene.bright:
        canvas.drawRect(area, Paint()..color = const Color(0xFFBFE6F7));
        canvas.drawRect(
            Rect.fromLTRB(
                area.left, size.height * 0.62, area.right, size.height),
            Paint()..color = const Color(0xFF9BD27A));
        canvas.drawCircle(Offset(area.left + 140 * k, 150 * k), 70 * k,
            Paint()..color = const Color(0xFFFFE066));
      case _Scene.busy:
        const colours = [
          Color(0xFFE4572E),
          Color(0xFF17BEBB),
          Color(0xFFFFC914),
          Color(0xFF2E282A),
          Color(0xFF76B041),
          Color(0xFFF7F7F2),
        ];
        final cell = 90 * k;
        var n = 0;
        for (var y = 0.0; y < size.height; y += cell) {
          for (var x = area.left; x < area.right; x += cell) {
            canvas.drawRect(Rect.fromLTWH(x, y, cell, cell),
                Paint()..color = colours[(n * 7 + (y ~/ cell) * 3) % 6]);
            n++;
          }
        }
      case _Scene.night:
        canvas.drawRect(area, Paint()..color = const Color(0xFF14213D));
        canvas.drawRect(
            Rect.fromLTRB(
                area.left, size.height * 0.62, area.right, size.height),
            Paint()..color = const Color(0xFF1B3A2B));
        canvas.drawCircle(Offset(area.left + 140 * k, 150 * k), 60 * k,
            Paint()..color = const Color(0xFFE9ECF5));
      case _Scene.pitchBlack:
        canvas.drawRect(area, Paint()..color = const Color(0xFF000000));
    }
    canvas.translate(speaker.left * k, speaker.top * k);
    if (scene != _Scene.pitchBlack) {
      paintMadeUpFigure(canvas, speaker.size * k);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.scene != scene || old.picture != picture;
}
