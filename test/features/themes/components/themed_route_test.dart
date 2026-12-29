// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/golden.dart';
import '../../../support/look_app.dart';

/// The themes' screen changes (plan motion-and-sound, T2; design system sections 3 and 6):
/// Zeichenblock lays a sheet on and tears it off, Bilderbuch turns a page, Nachtmarker
/// flickers; each ends within 450 ms, keeps the old screen out of reach, follows the system's
/// ways back and is a plain cut with reduced motion.
void main() {
  // the kids' Zeichenblock, the little ones' Bilderbuch, the teens' Nachtmarker
  const themes = {
    'kids': ScreenChanges.tearOrLay,
    'little': ScreenChanges.pageTurn,
    'teens': ScreenChanges.flicker,
  };
  final sizes = {
    'phone': goldenSizes['phone portrait']!,
    'tablet': goldenSizes['tablet landscape']!,
  };

  /// A first screen with a counting button at its foot and a way on; the second screen fills
  /// the view. [themed] opens it with `themedRoute`, else with a plain `MaterialPageRoute`.
  Widget home(ValueNotifier<int> taps, {bool themed = false, Offset? origin}) =>
      Scaffold(
        body: Builder(
          builder: (context) => Column(children: [
            TextButton(
              key: const ValueKey('next'),
              onPressed: () {
                Widget second(BuildContext _) => const Scaffold(
                    body: SizedBox.expand(
                        key: ValueKey('second'),
                        child: Center(child: Text('Zweite Seite'))));
                Navigator.of(context).push(themed
                    ? themedRoute<void>(second, origin: origin)
                    : MaterialPageRoute<void>(builder: second));
              },
              child: const Text('Weiter'),
            ),
            const Spacer(),
            TextButton(
              key: const ValueKey('old'),
              onPressed: () => taps.value++,
              child: const Text('Alt'),
            ),
          ]),
        ),
      );

  Future<void> setSize(WidgetTester tester, Size size) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  /// The widgets a running change wraps the screen in.
  Finder wrappers() => find.ancestor(
      of: find.byKey(const ValueKey('second')),
      matching: find.byWidgetPredicate((w) =>
          w is FractionalTranslation ||
          (w is ClipPath && w.clipper != null) ||
          w is Opacity));

  Future<void> sendBack(String method, [Map<String, Object?>? event]) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
              'flutter/backgesture',
              const StandardMethodCodec()
                  .encodeMethodCall(MethodCall(method, event)),
              (_) {});

  Map<String, Object?> backEvent(double progress) => {
        'touchOffset': <double>[8, 300],
        'progress': progress,
        'swipeEdge': 0,
      };

  test('the theme\'s word decides the change, and none is longer than 450 ms',
      () {
    for (final change in [...themes.values, 'somethingNew']) {
      final builder = LookPageTransitionsBuilder(change);
      expect(
          builder.transitionDuration, lessThanOrEqualTo(ScreenChanges.longest),
          reason: change);
      expect(builder.reverseTransitionDuration,
          lessThanOrEqualTo(ScreenChanges.longest),
          reason: change);
    }
    expect(ScreenChanges.longest, const Duration(milliseconds: 450));
    expect(ScreenChanges.usualOf(ThemeShapes.paperStrips),
        ScreenChanges.tearOrLay);
    expect(
        ScreenChanges.usualOf(ThemeShapes.bookPages), ScreenChanges.pageTurn);
    expect(ScreenChanges.usualOf(ThemeShapes.neonMarks), ScreenChanges.flicker);
  });

  for (final MapEntry(key: preset, value: change) in themes.entries) {
    for (final MapEntry(key: device, value: size) in sizes.entries) {
      testWidgets(
          '$preset ($change, $device): the change ends within 450 ms, the old '
          'screen is out of reach during it, and back leaves the same way',
          (tester) async {
        await setSize(tester, size);
        final taps = ValueNotifier(0);
        await tester.pumpWidget(scopedLookApp(
            key: ValueKey('$preset $device'),
            preset: preset,
            home: home(taps)));
        await tester.pump();
        final theme =
            Theme.of(tester.element(find.byKey(const ValueKey('old'))));
        for (final platform in TargetPlatform.values) {
          expect(theme.pageTransitionsTheme.builders[platform],
              LookPageTransitionsBuilder(change),
              reason: '$platform');
        }
        final old = tester.getCenter(find.byKey(const ValueKey('old')));

        await tester.tap(find.byKey(const ValueKey('next')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        // under way: the screen is wrapped in its change
        expect(wrappers(), findsWidgets);
        // the old screen's button, wherever the new screen has not reached it yet
        await tester.tapAt(old);
        await tester.pump(const Duration(milliseconds: 60));
        expect(taps.value, 0);

        await tester.pump(const Duration(milliseconds: 330));
        await tester.pump();
        expect(tester.binding.hasScheduledFrame, isFalse,
            reason: 'done 450 ms after the push');
        // done: the screen alone, where it belongs
        expect(wrappers(), findsNothing);
        expect(tester.getRect(find.byKey(const ValueKey('second'))),
            Offset.zero & size);

        // the system's back (the button): the same change backwards, within the limit
        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const ValueKey('second')), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 390));
        await tester.pump();
        expect(find.byKey(const ValueKey('second')), findsNothing);
        expect(tester.binding.hasScheduledFrame, isFalse);
        await tester.tapAt(old);
        expect(taps.value, 1, reason: 'the first screen is back in reach');
      });

      testWidgets(
          '$preset ($change, $device): Android\'s predictive back moves the '
          'change with the finger, then leaves or stays', (tester) async {
        await setSize(tester, size);
        await tester.pumpWidget(scopedLookApp(
            key: ValueKey('$preset $device back'),
            preset: preset,
            home: home(ValueNotifier(0))));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('next')));
        await tester.pumpAndSettle();
        expect(wrappers(), findsNothing);

        // given up: the screen stays
        await sendBack('startBackGesture', backEvent(0));
        await tester.pump();
        await sendBack('updateBackGestureProgress', backEvent(0.4));
        await tester.pump();
        expect(wrappers(), findsWidgets, reason: 'the change follows');
        await sendBack('cancelBackGesture');
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('second')), findsOneWidget);
        expect(wrappers(), findsNothing);

        // carried through: the screen is left
        await sendBack('startBackGesture', backEvent(0));
        await tester.pump();
        await sendBack('updateBackGestureProgress', backEvent(0.6));
        await tester.pump();
        await sendBack('commitBackGesture');
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('second')), findsNothing);
        expect(find.byKey(const ValueKey('next')), findsOneWidget);
      }, variant: TargetPlatformVariant.only(TargetPlatform.android));

      testWidgets(
          '$preset ($change, $device): on iOS a swipe from the edge goes back, '
          'a swipe across the content never changes the screen',
          (tester) async {
        await setSize(tester, size);
        await tester.pumpWidget(scopedLookApp(
            key: ValueKey('$preset $device swipe'),
            preset: preset,
            home: home(ValueNotifier(0))));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('next')));
        await tester.pumpAndSettle();

        // across the content: nothing
        await tester.dragFrom(Offset(size.width * 0.4, size.height / 2),
            Offset(size.width * 0.5, 0));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('second')), findsOneWidget);
        await tester.dragFrom(Offset(size.width * 0.9, size.height * 0.9),
            Offset(-size.width * 0.6, -40));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('second')), findsOneWidget);

        // from the edge, a little: it comes back
        final edge = Offset(6, size.height / 2);
        var gesture = await tester.startGesture(edge);
        await gesture.moveBy(const Offset(30, 0));
        await gesture.moveBy(Offset(size.width * 0.15, 0));
        await tester.pump();
        expect(wrappers(), findsWidgets, reason: 'the change follows');
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('second')), findsOneWidget);
        expect(wrappers(), findsNothing);

        // from the edge, far: the screen is left
        gesture = await tester.startGesture(edge);
        await gesture.moveBy(const Offset(30, 0));
        await gesture.moveBy(Offset(size.width * 0.7, 0));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('second')), findsNothing);
        expect(find.byKey(const ValueKey('next')), findsOneWidget);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

      testWidgets(
          '$preset ($change, $device): with reduced motion the change is a '
          'plain cut', (tester) async {
        await setSize(tester, size);
        final sounds = HeardSounds();
        await tester.pumpWidget(scopedLookApp(
            key: ValueKey('$preset $device still'),
            preset: preset,
            sounds: sounds,
            disableAnimations: true,
            home: home(ValueNotifier(0))));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('next')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        expect(wrappers(), findsNothing);
        expect(tester.getRect(find.byKey(const ValueKey('second'))),
            Offset.zero & size);
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pump();
        // a cut in this direction too: the left screen is gone in the very next frame
        expect(find.byKey(const ValueKey('second')), findsNothing);
        await tester.pump(const Duration(milliseconds: 16));
        expect(wrappers(), findsNothing);
        expect(find.byKey(const ValueKey('second')), findsNothing);
        expect(
            find.byKey(const ValueKey('next')).hitTestable(), findsOneWidget);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('second')), findsNothing);
        // no rip and no page turn: nothing to hear either
        expect(sounds.played, isEmpty);
      });
    }

    testWidgets('$preset ($change): the family\'s "Less motion" cuts as well',
        (tester) async {
      await tester.pumpWidget(scopedLookApp(
          key: ValueKey('$preset less motion'),
          choice: LookChoice(preset: PresetId(preset), lessMotion: true),
          home: home(ValueNotifier(0))));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(wrappers(), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('$preset ($change): a change keeps the screen\'s state',
        (tester) async {
      var built = 0;
      await tester.pumpWidget(scopedLookApp(
          key: ValueKey('$preset state'),
          preset: preset,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const ValueKey('next'),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => _Counting(onInit: () => built++))),
                child: const Text('Weiter'),
              ),
            ),
          )));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(built, 1, reason: 'the screen is made once, not again at the end');
    });
  }

  testWidgets(
      'a screen change sounds once on opening and once on leaving, in the '
      'theme\'s sound', (tester) async {
    for (final (preset, sound) in [
      ('kids', SoundId.rip),
      ('little', SoundId.pageTurn),
      ('teens', SoundId.marker),
    ]) {
      final sounds = HeardSounds();
      await tester.pumpWidget(scopedLookApp(
          key: ValueKey('$preset sound'),
          preset: preset,
          sounds: sounds,
          home: home(ValueNotifier(0))));
      await tester.pump();
      expect(sounds.played, isEmpty, reason: 'the first screen is just there');
      await tester.tap(find.byKey(const ValueKey('next')));
      await tester.pumpAndSettle();
      expect(sounds.played, [sound], reason: preset);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sounds.played, [sound, sound], reason: preset);
    }
  });

  testWidgets(
      'the picture book\'s page turns from where it was taken: the corner, or '
      'the tab that themedRoute names', (tester) async {
    const size = Size(390, 844);
    await setSize(tester, size);

    /// Whether the new page is uncovered at [point] early in the turn.
    Future<bool> uncoveredAt(Offset point, {Offset? origin}) async {
      await tester.pumpWidget(scopedLookApp(
          key: UniqueKey(),
          preset: 'little',
          home: home(ValueNotifier(0), themed: true, origin: origin)));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final clip = tester.widget<ClipPath>(wrappers().first);
      final uncovered = clip.clipper!.getClip(size).contains(point);
      await tester.pumpAndSettle();
      return uncovered;
    }

    const corner = Offset(380, 834), top = Offset(60, 20);
    // from the lower outer corner by default
    expect(await uncoveredAt(corner), isTrue);
    expect(await uncoveredAt(top), isFalse);
    // from a tab at the top left
    expect(await uncoveredAt(top, origin: const Offset(40, 10)), isTrue);
    expect(await uncoveredAt(corner, origin: const Offset(40, 10)), isFalse);
  });

  // review of plan motion-and-sound: a back gesture let go leaves from where the finger was
  testWidgets(
      'the sheet leaves from where an edge swipe let go, without a jump',
      (tester) async {
    final size = sizes['phone']!;
    await setSize(tester, size);
    await tester.pumpWidget(scopedLookApp(home: home(ValueNotifier(0))));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(Offset(6, size.height / 2));
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(Offset(size.width * 0.6, 0));
    await tester.pump();
    final held = tester.getTopLeft(find.byKey(const ValueKey('second'))).dy;
    expect(held, lessThan(-size.height * 0.4));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final let = tester.getTopLeft(find.byKey(const ValueKey('second'))).dy;
    expect(let, lessThanOrEqualTo(held + 1), reason: 'it goes on upwards');
    expect(let, greaterThan(held - size.height * 0.2), reason: 'no leap');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('second')), findsNothing);
    // the gesture is over: the next screen opens with its own, eased change
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('second')), findsOneWidget);
    expect(wrappers(), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
      'the sheet leaves from where a predictive back let go, without a jump',
      (tester) async {
    final size = sizes['phone']!;
    await setSize(tester, size);
    await tester.pumpWidget(scopedLookApp(home: home(ValueNotifier(0))));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    await sendBack('startBackGesture', backEvent(0));
    await sendBack('updateBackGestureProgress', backEvent(0.6));
    await tester.pump();
    final held = tester.getTopLeft(find.byKey(const ValueKey('second'))).dy;
    expect(held, lessThan(-size.height * 0.4));
    await sendBack('commitBackGesture');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final let = tester.getTopLeft(find.byKey(const ValueKey('second'))).dy;
    expect(let, lessThanOrEqualTo(held + 1), reason: 'it goes on upwards');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('second')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    expect(wrappers(), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets(
      'where no swipe back is possible the edge keeps the screen\'s own drags',
      (tester) async {
    final size = sizes['phone']!;
    await setSize(tester, size);
    var dragged = 0.0;
    await tester.pumpWidget(scopedLookApp(
        home: Scaffold(
            body: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (d) => dragged += d.primaryDelta!,
      child: const SizedBox.expand(),
    ))));
    await tester.pump();
    // the first screen: nothing to go back to
    await tester.dragFrom(Offset(6, size.height / 2), const Offset(120, 0));
    await tester.pump();
    expect(dragged, greaterThan(60));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a theme word of a later version is a short fade',
      (tester) async {
    final kids = builtInKidsPreset;
    final theme = themeDataFor(kids, screenChange: 'somethingNew');
    await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) => TextButton(
            key: const ValueKey('next'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) =>
                    const SizedBox.expand(key: ValueKey('second')))),
            child: const Text('Weiter'),
          ),
        )));
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final opacity = tester.widget<Opacity>(wrappers().first).opacity;
    expect(opacity, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(wrappers(), findsNothing);
  });
}

class _Counting extends StatefulWidget {
  const _Counting({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_Counting> createState() => _CountingState();
}

class _CountingState extends State<_Counting> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: SizedBox.expand(key: ValueKey('second')));
}
