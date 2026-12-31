// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../tool/themes_gallery/component_demos.dart';
import '../../../../tool/themes_gallery/made_up.dart';
import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// The components' goldens (plan theme-components, Acceptance): every component in every
/// preset, finished, at a phone's and at a tablet's component sizes (boards of at most
/// 400 × 300 points; the sheet and the item page also on a wide board, where they are a side
/// panel and two columns), the kids' preset also at text scale 2.0 and in landscape. The boards
/// are put together from the gallery's demos. Seeded, so the same picture every run; Linux is
/// the reference (test/support/golden.dart).
///
/// The ground is its plain colour: the paper's tooth is the painter's own goldens' matter, and
/// its grain would make these boards twice as heavy. They are kept at pixel ratio 1, so about ninety boards stay small in the repository. A
/// preview run on another platform (`KRITZEL_GOLDEN_PREVIEW`) paints them at ratio 2, to look
/// at the strokes (`KRITZEL_GOLDEN_PREVIEW_RATIO` sets another).
final double _ratio = goldenPreviewDir != null && !comparesGoldens
    ? double.parse(Platform.environment['KRITZEL_GOLDEN_PREVIEW_RATIO'] ?? '2')
    : 1;

const _goldenKey = ValueKey('golden');
const _measureKey = ValueKey('measure');

/// A tablet's component scale on a board (a tablet's own is up to 1.7; the board is small).
const _tablet = 1.45;

/// A phone's board is 400 points wide, a tablet's wider by its scale.
double _width(double scale) => (400 * scale).roundToDouble();

/// Shows [child] in [preset] and compares it with the golden [name]. Without a [size] the
/// board is [width] wide and as high as the child needs; with one the child fills it.
Future<void> _show(
  WidgetTester tester,
  String name, {
  required String preset,
  required Widget child,
  double width = 400,
  Size? size,
  double scale = 1,
  double textScale = 1,
  Future<void> Function()? then,
}) async {
  final media = await loadTestMedia(tester);
  await tester.runAsync(loadThemeFonts);
  Widget app() => RepaintBoundary(
        key: _goldenKey,
        child: lookTestApp(media,
            preset: preset,
            scale: scale,
            textScale: textScale,
            locale: const Locale('de'),
            fill: size != null,
            tooth: false,
            child: size != null
                ? child
                : Padding(
                    key: _measureKey,
                    padding: const EdgeInsets.all(8),
                    child: child)),
      );
  setGoldenView(tester, size ?? Size(width, 1600), pixelRatio: _ratio);
  await tester.pumpWidget(app());
  await tester.pump();
  if (size == null) {
    final needed = tester.getSize(find.byKey(_measureKey));
    setGoldenView(tester, Size(width, needed.height.ceilToDouble()),
        pixelRatio: _ratio);
    await tester.pump();
  }
  if (then != null) await then();
  await expectGolden(tester, name, finder: find.byKey(_goldenKey));
}

/// A phone upright (a bottom sheet, the zones under the picture) and a tablet lying (a side
/// panel, the zones beside the picture).
const _tallBoard = Size(380, 600);
const _wideBoard = Size(760, 560);

void main() {
  for (final preset in testPresets) {
    for (final (device, scale) in [('phone', 1.0), ('tablet', _tablet)]) {
      testWidgets('$preset, $device: heading and actions', (tester) async {
        await _show(tester, 'comp_actions_${preset}_$device',
            preset: preset,
            scale: scale,
            width: _width(scale),
            child: const Column(mainAxisSize: MainAxisSize.min, children: [
              HeadingDemo(),
              SizedBox(height: 6),
              ButtonDemo(),
            ]));
      });

      testWidgets('$preset, $device: tabs and tiles', (tester) async {
        await _show(tester, 'comp_tabs_${preset}_$device',
            preset: preset,
            scale: scale,
            width: _width(scale),
            child: const Column(mainAxisSize: MainAxisSize.min, children: [
              TabsDemo(),
              SizedBox(height: 10),
              TileDemo(),
            ]));
      });

      testWidgets('$preset, $device: the filter bar, marks and the pick bar',
          (tester) async {
        await _show(tester, 'comp_finding_${preset}_$device',
            preset: preset,
            scale: scale,
            width: _width(scale),
            child: const Column(mainAxisSize: MainAxisSize.min, children: [
              FilterBarDemo(),
              SizedBox(height: 6),
              PickBarDemo(),
            ]));
      });

      testWidgets('$preset, $device: dialog, card and note', (tester) async {
        await _show(tester, 'comp_surfaces_${preset}_$device',
            preset: preset,
            scale: scale,
            width: _width(scale),
            child: const Column(mainAxisSize: MainAxisSize.min, children: [
              SurfacesDemo(openers: false),
              DialogDemo(),
            ]));
      });

      testWidgets('$preset, $device: the steps', (tester) async {
        await _show(tester, 'comp_steps_${preset}_$device',
            preset: preset,
            scale: scale,
            width: _width(scale),
            child: const StepsDemo());
      });

      // phone: a bottom sheet and the zones under the picture; tablet: a side panel and the
      // zones beside the picture (a wide board)
      final wide = device == 'tablet';
      testWidgets('$preset, $device: the filter sheet', (tester) async {
        await _show(tester, 'comp_sheet_${preset}_$device',
            preset: preset,
            size: wide ? _wideBoard : _tallBoard,
            scale: wide ? 1.3 : 1,
            child: Builder(
                builder: (context) => KritzelButton(
                    key: const ValueKey('open'),
                    label: 'Filter',
                    rank: ActionRank.secondary,
                    onPressed: () => showFilterSheet(context,
                        groups: demoFilterGroups,
                        groupings: demoGroupings,
                        onChanged: (_, __) {},
                        onGrouping: (_) {},
                        onClear: () {}))), then: () async {
          await tester.tap(find.byKey(const ValueKey('open')));
          await tester.pumpAndSettle();
          expect(
              find.byKey(
                  ValueKey(wide ? 'paperSidePanel' : 'paperBottomSheet')),
              findsOneWidget);
        });
      });

      testWidgets('$preset, $device: the item page', (tester) async {
        await _show(tester, 'comp_item_${preset}_$device',
            preset: preset,
            size: wide ? _wideBoard : _tallBoard,
            scale: wide ? 1.3 : 1,
            child: const ItemPageDemo());
      });

      for (final tone in CaptionTone.values) {
        testWidgets('$preset, $device: captions, ${tone.name} tone',
            (tester) async {
          // fills none (with the outlined text), soft (60 or 70 %) and solid (94 %), each
          // over a bright and over a dark made-up picture
          await _show(tester, 'comp_captions_${preset}_${tone.name}_$device',
              preset: preset,
              scale: scale,
              size: Size(_width(scale), (330 * scale).roundToDouble()),
              child: Column(children: [
                for (final fill in [CaptionFill.none, null, CaptionFill.solid])
                  Expanded(
                    child: Row(children: [
                      for (final dark in [false, true])
                        Expanded(
                            child: CaptionDemo(
                                tone: tone,
                                fill: fill,
                                darkPicture: dark,
                                fontSize: scale == 1 ? 13 : 15,
                                tailTip: const Offset(24, 52))),
                    ]),
                  ),
              ]));
        });
      }
    }

    testWidgets('$preset: what lies over a picture, and a screen\'s note',
        (tester) async {
      await _show(tester, 'comp_overlay_$preset',
          preset: preset, child: const OverlayDemo());
    });

    testWidgets('$preset: Material\'s controls in the preset\'s theme',
        (tester) async {
      await _show(tester, 'comp_form_$preset',
          preset: preset, child: const FormDemo());
    });

    testWidgets('$preset: the icons of tier 1 and the logo', (tester) async {
      await _show(tester, 'comp_icons_$preset',
          preset: preset, child: const IconsDemo(size: 44));
    });

    testWidgets('$preset: every other icon in the common form', (tester) async {
      await _show(tester, 'comp_icons_common_$preset',
          preset: preset,
          child: IconsDemo(ids: [
            for (final id in KIcons.all)
              if (!KIcons.tier1.contains(id)) id,
          ], size: 28, logo: false));
    });
  }

  // the three themes' edges: Zeichenblock and Bilderbuch a shadow, Nachtmarker the sticker edge
  for (final preset in ['kids', 'little', 'teens']) {
    testWidgets('$preset: the cut-out frame', (tester) async {
      final figure = await madeUpCutOut(tester, width: 240, height: 320);
      addTearDown(figure.dispose);
      await _show(tester, 'comp_cutout_$preset',
          preset: preset, child: CutOutDemo(image: RawImageProvider(figure)));
    });
  }

  // the kids' preset at text scale 2.0 and in landscape
  testWidgets('kids at text scale 2.0: heading and actions', (tester) async {
    await _show(tester, 'comp_actions_kids_scale2',
        preset: 'kids',
        textScale: 2,
        child: const Column(mainAxisSize: MainAxisSize.min, children: [
          HeadingDemo(),
          ButtonDemo(long: true),
        ]));
  });

  testWidgets('kids at text scale 2.0: the filter bar and the pick bar',
      (tester) async {
    await _show(tester, 'comp_finding_kids_scale2',
        preset: 'kids',
        textScale: 2,
        child: const Column(mainAxisSize: MainAxisSize.min, children: [
          FilterBarDemo(),
          PickBarDemo(),
        ]));
  });

  testWidgets('kids in landscape: the side rail beside the filter bar',
      (tester) async {
    await _show(tester, 'comp_tabs_kids_landscape',
        preset: 'kids',
        width: 560,
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TabsDemo(axis: Axis.vertical),
            SizedBox(width: 10),
            Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              FilterBarDemo(),
              SizedBox(height: 8),
              StepsDemo(states: [StepStatus.done, StepStatus.open]),
            ])),
          ],
        ));
  });

  test('every board has its golden file (written on Linux, the reference)', () {
    final names = [
      for (final preset in testPresets) ...[
        for (final device in ['phone', 'tablet']) ...[
          for (final board in [
            'actions', 'tabs', 'finding', 'surfaces', 'steps', 'sheet',
            'item', //
            'captions_day', 'captions_night',
          ])
            board.startsWith('captions')
                ? 'comp_${board.replaceFirst('_', '_${preset}_')}_$device'
                : 'comp_${board}_${preset}_$device',
        ],
        'comp_form_$preset',
        'comp_overlay_$preset',
        'comp_icons_$preset',
        'comp_icons_common_$preset',
      ],
      for (final preset in ['kids', 'little', 'teens']) 'comp_cutout_$preset',
      'comp_actions_kids_scale2',
      'comp_finding_kids_scale2',
      'comp_tabs_kids_landscape',
    ];
    expect(names, hasLength(94));
    for (final name in names) {
      expect(File('$goldenDir$name.png').existsSync(), isTrue,
          reason: '$name.png');
    }
  });
}
