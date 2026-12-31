// SPDX-License-Identifier: AGPL-3.0-or-later

// The one door into "Made together" (plan made-together): it opens the page of a picture or
// a story, and a page that is already open below is returned to instead of opened twice
// (like a thing's page, ADR-0033).

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/item_links.dart';
import 'package:kritzel_theater/app/made_together_wiring.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart' show ItemLinks;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show MadeTogetherScreen, madeTogetherRouteName;
import 'package:material_ui/material_ui.dart';

import '../features/drawings/library_tabs/library_tab_harness.dart';
import '../support/finding.dart';

void main() {
  final h = LibraryTabHarness.install();

  test('the page\'s route is named like a thing\'s page, by its subject', () {
    const picture = ResourceRef(ResourceKind.drawing, 'd1');
    const story = ResourceRef(ResourceKind.story, 'd1');
    expect(
        ItemLinks.isItemRoute(
            RouteSettings(name: madeTogetherRouteName(picture))),
        isTrue);
    expect(madeTogetherRouteName(picture), isNot(madeTogetherRouteName(story)));
    // Never the picture's own page.
    expect(madeTogetherRouteName(picture), isNot(ItemLinks.routeName(picture)));
  });

  testWidgets(
      'it opens the page; from a page above, the open one is returned to',
      (tester) async {
    await h.fill(tester);
    final routes = ItemRoutes();
    final subject = ResourceRef(ResourceKind.drawing, h.room.id.value);
    final other = ResourceRef(ResourceKind.drawing, h.sheet.id.value);
    await h.pump(tester, const Size(1180, 820), const Text('home'),
        locale: 'en',
        observers: [routes],
        extra: [itemRoutesProvider.overrideWithValue(routes)]);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    openMadeTogetherPage(tester.element(saying('home')), subject);
    await h.settle(tester);
    expect(find.byType(MadeTogetherScreen), findsOneWidget);
    expect(routes.isOpen(madeTogetherRouteName(subject)), isTrue);

    // A thing's page above it, and from there "Made together" again.
    navigator.push(MaterialPageRoute<void>(
        settings: ItemLinks.routeOf(subject),
        builder: (_) => const Scaffold(body: Text('picture page'))));
    await h.settle(tester);
    openMadeTogetherPage(tester.element(saying('picture page')), subject);
    await h.settle(tester);
    expect(saying('picture page'), findsNothing);
    expect(find.byType(MadeTogetherScreen), findsOneWidget);
    navigator.pop();
    await h.settle(tester);
    expect(saying('home'), findsOneWidget,
        reason: 'one page was open, not two');

    // Another subject's page is its own page.
    openMadeTogetherPage(tester.element(saying('home')), subject);
    await h.settle(tester);
    openMadeTogetherPage(
        tester.element(find.byType(MadeTogetherScreen)), other);
    await h.settle(tester);
    expect(
        tester
            .widget<MadeTogetherScreen>(find.byType(MadeTogetherScreen).last)
            .subject,
        other);
    expect(routes.isOpen(madeTogetherRouteName(subject)), isTrue);
    expect(routes.isOpen(madeTogetherRouteName(other)), isTrue);
    expect(tester.takeException(), isNull);
  });
}
