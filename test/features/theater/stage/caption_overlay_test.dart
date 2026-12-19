// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_port.dart';
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/caption_overlay.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late ValueNotifier<Caption?> caption;

  setUp(() => caption = ValueNotifier(null));
  tearDown(() => caption.dispose());

  Future<void> pump(WidgetTester tester, {double stageHeight = 360}) =>
      tester.pumpWidget(MaterialApp(
        home: Center(
          child: SizedBox(
            width: stageHeight * 16 / 9,
            height: stageHeight,
            child: CaptionOverlay(caption: caption, stageHeight: stageHeight),
          ),
        ),
      ));

  /// The spans of the caption text: (text, bold, italic).
  List<(String, bool, bool)> spans(WidgetTester tester) {
    final rich = tester.widget<RichText>(find.descendant(
        of: find.byKey(const ValueKey('caption')),
        matching: find.byType(RichText)));
    final result = <(String, bool, bool)>[];
    rich.text.visitChildren((span) {
      if (span is TextSpan && span.text != null) {
        result.add((
          span.text!,
          span.style?.fontWeight == FontWeight.bold,
          span.style?.fontStyle == FontStyle.italic,
        ));
      }
      return true;
    });
    return result;
  }

  testWidgets('a role caption shows the name in bold before the text',
      (tester) async {
    await pump(tester);
    caption.value = const Caption(speakerName: 'Fox', text: 'Hello, Hedgehog!');
    await tester.pump();
    expect(spans(tester), [
      ('Fox: ', true, false),
      ('Hello, Hedgehog!', false, false),
    ]);
  });

  testWidgets('a narrator caption has no name and is italic', (tester) async {
    await pump(tester);
    caption.value = const Caption(speakerName: null, text: 'Once upon a time');
    await tester.pump();
    expect(spans(tester), [('Once upon a time', false, true)]);
  });

  testWidgets('clearing the caption hides it', (tester) async {
    await pump(tester);
    caption.value = const Caption(speakerName: 'Fox', text: 'Hi');
    await tester.pump();
    expect(find.byKey(const ValueKey('caption')), findsOneWidget);
    caption.value = null;
    await tester.pump();
    expect(find.byKey(const ValueKey('caption')), findsNothing);
  });

  testWidgets('the font is 5 % of the stage height, at most three lines',
      (tester) async {
    await pump(tester, stageHeight: 400);
    caption.value = const Caption(speakerName: 'Fox', text: 'Hi');
    await tester.pump();
    final text = tester.widget<Text>(find.descendant(
        of: find.byKey(const ValueKey('caption')),
        matching: find.byType(Text)));
    expect(text.style!.fontSize, 20);
    expect(text.maxLines, 3);
  });

  testWidgets('a very long line stays inside the band', (tester) async {
    await pump(tester, stageHeight: 300);
    caption.value = Caption(speakerName: 'Fox', text: 'word ' * 200);
    await tester.pump();
    expect(tester.takeException(), isNull);
    final band = tester.getRect(find.byKey(const ValueKey('caption')));
    expect(band.height, lessThan(300 * 0.5));
  });

  group('speech bubble', () {
    late ValueNotifier<Offset?> head;
    setUp(() => head = ValueNotifier(null));
    tearDown(() => head.dispose());

    const foxLine = Caption(
        speakerName: 'Fox', text: 'Hello, Hedgehog!', role: RoleId('fox'));

    /// Pumps the overlay in the stage box of a [screen]; returns the box (logical pixels).
    Future<Rect> pumpBubble(WidgetTester tester, Size screen) async {
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final box = StageGeometry.stageBox(screen);
      await tester.pumpWidget(MaterialApp(
        home: Stack(children: [
          Positioned.fromRect(
            rect: box,
            child: CaptionOverlay(
              caption: caption,
              stageHeight: box.height,
              style: CaptionStyle.bubble,
              speakerHead: head,
            ),
          ),
        ]),
      ));
      return box;
    }

    RenderSpeechBubble bubble(WidgetTester tester) =>
        tester.renderObject(find.byKey(const ValueKey('speechBubble')));

    for (final (screen, label) in const [
      (Size(390, 844), 'phone portrait'),
      (Size(844, 390), 'phone landscape'),
      (Size(820, 1180), 'tablet portrait'),
      (Size(1366, 1024), 'tablet landscape'),
    ]) {
      testWidgets('sits above the head with its tail on it on a $label',
          (tester) async {
        final box = await pumpBubble(tester, screen);
        final scale = box.height / StageGeometry.height;
        head.value = const Offset(800, 450);
        caption.value = foxLine;
        await tester.pump();
        expect(tester.takeException(), isNull);

        final render = bubble(tester);
        final headPx = const Offset(800, 450) * scale;
        expect(render.above, isTrue);
        expect(render.tailTip, headPx);
        expect(render.bubble.bottom, lessThan(headPx.dy));
        expect(render.bubble.center.dx, closeTo(headPx.dx, 0.5));
        expect(render.bubble.width, lessThanOrEqualTo(box.width * 0.45 + 0.5));
        // The text, without the speaker's name.
        expect(find.text('Hello, Hedgehog!'), findsOneWidget);
        expect(find.textContaining('Fox'), findsNothing);
        final text = tester.getRect(find.byKey(const ValueKey('caption')));
        expect(text.top, greaterThanOrEqualTo(box.top));

        // The narrator uses the band.
        caption.value =
            const Caption(speakerName: null, text: 'Once upon a time');
        await tester.pump();
        expect(find.byKey(const ValueKey('speechBubble')), findsNothing);
        expect(find.byKey(const ValueKey('caption')), findsOneWidget);
      });
    }

    testWidgets('is clamped at the stage edges and follows the figure',
        (tester) async {
      final box = await pumpBubble(tester, const Size(844, 390));
      final scale = box.height / StageGeometry.height;
      head.value = const Offset(10, 500);
      caption.value = foxLine;
      await tester.pump();
      var render = bubble(tester);
      expect(render.bubble.left, greaterThan(0));
      expect(render.tailTip, const Offset(10, 500) * scale);

      head.value = const Offset(1590, 500);
      await tester.pump();
      render = bubble(tester);
      expect(render.bubble.right, lessThan(box.width));
      expect(render.tailTip.dx, closeTo(1590 * scale, 1e-6));
    });

    testWidgets('goes below the head when there is no room above',
        (tester) async {
      final box = await pumpBubble(tester, const Size(1366, 1024));
      final scale = box.height / StageGeometry.height;
      head.value = const Offset(800, 40);
      caption.value = foxLine;
      await tester.pump();
      final render = bubble(tester);
      expect(render.above, isFalse);
      expect(render.bubble.top, greaterThan(40 * scale));
      expect(render.bubble.bottom, lessThanOrEqualTo(box.height));
    });

    testWidgets('a line too long for the bubble uses the band', (tester) async {
      await pumpBubble(tester, const Size(844, 390));
      head.value = const Offset(800, 450);
      caption.value = Caption(
          speakerName: 'Fox', text: 'word ' * 40, role: const RoleId('fox'));
      await tester.pump();
      expect(find.byKey(const ValueKey('speechBubble')), findsNothing);
      expect(find.byKey(const ValueKey('caption')), findsOneWidget);
    });

    testWidgets('uses the band while the head is unknown', (tester) async {
      await pumpBubble(tester, const Size(844, 390));
      caption.value = foxLine;
      await tester.pump();
      expect(find.byKey(const ValueKey('speechBubble')), findsNothing);
      expect(find.byKey(const ValueKey('caption')), findsOneWidget);
    });
  });
}
