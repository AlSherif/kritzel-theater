// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/look_app.dart';
import '../../../support/media.dart';

/// The visit pace (plan motion-and-sound, T1; design system section 6): a screen with a
/// `ScreenHeading` draws in slowly the first time it is shown since the app started, twice as
/// fast afterwards and on coming back; the grown-ups' graphite draws once per visit.
void main() {
  /// A screen: its heading, an icon and a button that opens [next].
  Widget screen(String title,
          {Widget? next, bool pictures = false, String? screenId}) =>
      Scaffold(
        body: Builder(
          builder: (context) => Column(children: [
            ScreenHeading(title, screenId: screenId, pictures: pictures),
            DrawnIcon(KIcons.library, key: ValueKey('icon $title')),
            if (next != null)
              KritzelButton(
                label: 'Weiter',
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => next)),
              ),
          ]),
        ),
      );

  /// How the elements drawn below the widget [key] draw in.
  Iterable<DrawnBox> drawn(WidgetTester tester, Key key) => tester.widgetList(
      find.descendant(of: find.byKey(key), matching: find.byType(DrawnBox)));

  DrawIn paceOfScreen(WidgetTester tester, String title) {
    final paces = {
      for (final box in drawn(tester, ValueKey('icon $title'))) box.drawIn,
      tester
          .widget<DrawnBox>(find
              .descendant(
                  of: find.byType(ScreenHeading),
                  matching: find.byType(DrawnBox))
              .last)
          .drawIn,
    };
    expect(paces, hasLength(1), reason: 'one pace for the whole screen');
    return paces.single;
  }

  Object? visitOfScreen(WidgetTester tester, String title) =>
      drawn(tester, ValueKey('icon $title')).single.visit;

  testWidgets(
      'the first visit is slow, the second and coming back are fast, a new '
      'app run is slow again', (tester) async {
    await tester.pumpWidget(scopedLookApp(
        key: const ValueKey('run 1'),
        home: screen('Bibliothek', next: screen('Figur'))));
    await tester.pump();
    expect(paceOfScreen(tester, 'Bibliothek'), DrawIn.first);
    final firstVisit = visitOfScreen(tester, 'Bibliothek');
    expect(firstVisit, isNotNull);

    // a screen never seen: slow
    await tester.tap(find.bySemanticsLabel('Weiter'));
    await tester.pumpAndSettle();
    expect(paceOfScreen(tester, 'Figur'), DrawIn.first);

    // coming back: the later pace, and a new visit, so everything draws in again
    await tester.tap(find.byKey(const ValueKey('screenHeadingBack')));
    await tester.pumpAndSettle();
    expect(paceOfScreen(tester, 'Bibliothek'), DrawIn.later);
    final back = visitOfScreen(tester, 'Bibliothek');
    expect(identical(back, firstVisit), isFalse);

    // the second visit of a screen (a new route): the later pace
    await tester.tap(find.bySemanticsLabel('Weiter'));
    await tester.pumpAndSettle();
    expect(paceOfScreen(tester, 'Figur'), DrawIn.later);

    // coming back once more: again a new visit
    await tester.tap(find.byKey(const ValueKey('screenHeadingBack')));
    await tester.pumpAndSettle();
    expect(paceOfScreen(tester, 'Bibliothek'), DrawIn.later);
    expect(identical(visitOfScreen(tester, 'Bibliothek'), back), isFalse);

    // a new app run remembers nothing
    await tester.pumpWidget(scopedLookApp(
        key: const ValueKey('run 2'), home: screen('Bibliothek')));
    await tester.pump();
    expect(paceOfScreen(tester, 'Bibliothek'), DrawIn.first);
  });

  testWidgets(
      'what is built before the heading joins the visit in the next frame',
      (tester) async {
    // the body above the heading in the build order (as a Scaffold builds its body before
    // its app bar)
    await tester.pumpWidget(scopedLookApp(
        home: const Scaffold(
            body: Column(children: [
      DrawnIcon(KIcons.library, key: ValueKey('icon Bibliothek')),
      ScreenHeading('Bibliothek'),
    ]))));
    await tester.pump();
    expect(paceOfScreen(tester, 'Bibliothek'), DrawIn.first);
    expect(visitOfScreen(tester, 'Bibliothek'), isNotNull);
  });

  testWidgets('a closed dialog is no coming back', (tester) async {
    await tester.pumpWidget(scopedLookApp(home: screen('Bibliothek')));
    await tester.pump();
    final visit = visitOfScreen(tester, 'Bibliothek');
    final context = tester.element(find.byType(ScreenHeading));
    showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(content: Text('Frage')));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('Frage'))).pop();
    await tester.pumpAndSettle();
    expect(identical(visitOfScreen(tester, 'Bibliothek'), visit), isTrue);
    expect(paceOfScreen(tester, 'Bibliothek'), DrawIn.first);
  });

  testWidgets('a screen is known by its id, not by its title', (tester) async {
    await tester.pumpWidget(scopedLookApp(
        home: screen('Library',
            screenId: 'library',
            next: screen('Bibliothek', screenId: 'library'))));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Weiter'));
    await tester.pumpAndSettle();
    expect(paceOfScreen(tester, 'Bibliothek'), DrawIn.later);
  });

  testWidgets('without a heading nothing counts visits: the look as it is',
      (tester) async {
    await tester.pumpWidget(scopedLookApp(
        home: const Scaffold(
            body: DrawnIcon(KIcons.library, key: ValueKey('icon')))));
    await tester.pump();
    final box = drawn(tester, const ValueKey('icon')).single;
    expect(box.drawIn, DrawIn.finished);
    expect(box.visit, isNull);
    expect(
        VisitPace.of(tester.element(find.byKey(const ValueKey('icon')))).visit,
        isNull);
  });

  testWidgets(
      'the grown-ups\' graphite at random draws once per visit, the same for '
      'everything on the screen', (tester) async {
    await tester.pumpWidget(scopedLookApp(
        choice: const LookChoice(
            preset: PresetId.grown, graphite: GraphiteUse.random),
        visits: VisitLog(random: math.Random(4)),
        home: screen('Bibliothek', next: screen('Figur'))));
    await tester.pump();
    final seen = <GraphiteVariant>{};
    for (var i = 0; i < 12; i++) {
      final heading = KritzelThemeScope.of(tester.element(find.descendant(
          of: find.byType(ScreenHeading), matching: find.byType(WrittenText))));
      final icon = KritzelThemeScope.of(
          tester.element(find.byKey(const ValueKey('icon Bibliothek'))));
      final visit = VisitPace.of(
              tester.element(find.byKey(const ValueKey('icon Bibliothek'))))
          .visit!;
      expect(heading.variant, icon.variant, reason: 'visit $i');
      expect(icon.variant,
          visit.shadedDraw ? GraphiteVariant.shaded : GraphiteVariant.line,
          reason: 'visit $i');
      // every element is painted in that variant's medium
      final media = {
        for (final box in tester.widgetList<DrawnBox>(find.byType(DrawnBox)))
          box.style.medium,
      };
      expect(media, hasLength(1), reason: 'visit $i');
      seen.add(icon.variant);
      // away and back: the next visit
      await tester.tap(find.bySemanticsLabel('Weiter'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('screenHeadingBack')));
      await tester.pumpAndSettle();
    }
    expect(seen, {GraphiteVariant.line, GraphiteVariant.shaded},
        reason: 'twelve seeded visits draw both');
  });

  testWidgets('by content, a screen marked pictures is shaded, another is line',
      (tester) async {
    for (final (pictures, variant) in [
      (true, GraphiteVariant.shaded),
      (false, GraphiteVariant.line),
    ]) {
      await tester.pumpWidget(scopedLookApp(
          key: ValueKey(pictures),
          choice: const LookChoice(
              preset: PresetId.grown, graphite: GraphiteUse.byContent),
          home: screen('Start', pictures: pictures)));
      await tester.pump();
      final look = KritzelThemeScope.of(
          tester.element(find.byKey(const ValueKey('icon Start'))));
      expect(look.variant, variant, reason: 'pictures: $pictures');
    }
  });

  testWidgets('an element given another visit draws in again', (tester) async {
    final media = await loadTestMedia(tester);
    final style = testStyle('kids');
    const text = DrawableText('Hallo', penFont: 'hsans', size: 30);
    Widget box(Object visit) => mediaTestApp(media,
        child: Center(
            child: SizedBox(
                width: 200,
                child: DrawnBox(
                    drawable: text,
                    style: style,
                    drawIn: DrawIn.later,
                    visit: visit))));
    final first = Object();
    await tester.pumpWidget(box(first));
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    // built again for the same visit: it stays as it is
    await tester.pumpWidget(box(first));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    // another visit: drawn in again
    await tester.pumpWidget(box(Object()));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpAndSettle();
  });

  test('the log: first, later, and a route keeps its screen', () {
    final log = VisitLog(random: math.Random(1));
    final a = MaterialPageRoute<void>(builder: (_) => const SizedBox());
    final b = MaterialPageRoute<void>(builder: (_) => const SizedBox());
    expect(log.visitOf(a), isNull);
    final first = log.declare(a, 'library');
    expect(first.first, isTrue);
    expect(identical(log.declare(a, 'library'), first), isTrue);
    expect(identical(log.declare(a, 'renamed'), first), isTrue);
    expect(log.declare(b, 'library').first, isFalse);
    var told = 0;
    log.addListener(() => told++);
    log.shownAgain(a);
    expect(log.visitOf(a)!.first, isFalse);
    expect(identical(log.visitOf(a), first), isFalse);
    expect(told, 1);
    // a route without a screen is not counted
    log.shownAgain(MaterialPageRoute<void>(builder: (_) => const SizedBox()));
    expect(told, 1);
  });
}
