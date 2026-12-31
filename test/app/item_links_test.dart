// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app_overrides.dart';
import 'package:kritzel_theater/app/item_links.dart';
import 'package:kritzel_theater/app/store_build.dart';
import 'package:kritzel_theater/features/audio/audio.dart' as audio;
import 'package:kritzel_theater/features/drawings/drawings.dart' as drawings;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart' as stories;
import 'package:material_ui/material_ui.dart';

import '../support/finding.dart';

// The doors between the things' pages (ADR-0033): wired once, the same pair for every module;
// a page that is open below is returned to instead of opened twice.

Route<void> _page(ResourceRef item, String text) => MaterialPageRoute<void>(
    settings: drawings.ItemLinks.routeOf(item),
    builder: (_) => Scaffold(body: Text(text)));

void main() {
  const figure = ResourceRef(ResourceKind.figure, 'f1');
  const stageSet = ResourceRef(ResourceKind.stageSet, 's1');

  test('unwired, nothing opens and nothing is pictured', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    for (final (open, preview) in [
      (
        container.read(drawings.drawingsItemLinksProvider).open,
        container.read(drawings.drawingsItemLinksProvider).preview
      ),
      (
        container.read(stories.storiesItemLinksProvider).open,
        container.read(stories.storiesItemLinksProvider).preview
      ),
      (
        container.read(audio.soundItemLinksProvider).open,
        container.read(audio.soundItemLinksProvider).preview
      ),
    ]) {
      expect(open, isNull);
      expect(preview, isNull);
    }
  });

  test('appOverrides wires the same doors into every module with pages', () {
    final container =
        ProviderContainer(overrides: appOverrides(storeBuild: StoreBuild.play));
    addTearDown(container.dispose);
    expect(container.read(drawings.drawingsItemLinksProvider).open,
        same(openItem));
    expect(
        container.read(stories.storiesItemLinksProvider).open, same(openItem));
    expect(container.read(audio.soundItemLinksProvider).open, same(openItem));
    expect(container.read(drawings.drawingsItemLinksProvider).preview,
        same(previewItem));
    expect(container.read(stories.storiesItemLinksProvider).preview,
        same(previewItem));
    expect(container.read(audio.soundItemLinksProvider).preview,
        same(previewItem));
  });

  test('every module names a thing\'s page route the same way', () {
    for (final kind in ResourceKind.values) {
      final item = ResourceRef(kind, 'x/y');
      final name = drawings.ItemLinks.routeName(item);
      expect(stories.ItemLinks.routeName(item), name);
      expect(audio.ItemLinks.routeName(item), name);
      expect(name, contains(kind.name));
    }
  });

  test('a plate\'s page is its figure\'s, a screen\'s its stage set\'s', () {
    expect(pageOf(const ResourceRef(ResourceKind.plate, 'p1')),
        const ResourceRef(ResourceKind.figure, 'p1'));
    expect(pageOf(const ResourceRef(ResourceKind.screen, 's1/a')), stageSet);
    for (final kind in [
      ResourceKind.drawing,
      ResourceKind.figure,
      ResourceKind.stageSet,
      ResourceKind.story,
      ResourceKind.recording,
    ]) {
      expect(pageOf(ResourceRef(kind, 'x')), ResourceRef(kind, 'x'));
    }
  });

  testWidgets(
      'a page that is open below is returned to, with everything above it '
      'closed, a dialog included', (tester) async {
    final routes = ItemRoutes();
    await tester.pumpWidget(ProviderScope(
      overrides: [itemRoutesProvider.overrideWithValue(routes)],
      child: MaterialApp(
          navigatorObservers: [routes],
          home: const Scaffold(body: Text('home'))),
    ));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(_page(figure, 'figure page'));
    await tester.pumpAndSettle();
    navigator.push(_page(stageSet, 'stage set page'));
    await tester.pumpAndSettle();
    expect(routes.isOpen(drawings.ItemLinks.routeName(figure)), isTrue);
    expect(routes.isOpen(drawings.ItemLinks.routeName(stageSet)), isTrue);
    showDialog<void>(
        context: tester.element(saying('stage set page')),
        builder: (_) => const AlertDialog(content: Text('dialog')));
    await tester.pumpAndSettle();

    // From the dialog on the stage set's page: back down to the figure's page.
    await openItem(tester.element(saying('dialog')), figure);
    await tester.pumpAndSettle();
    expect(saying('figure page'), findsOneWidget);
    expect(saying('stage set page'), findsNothing);
    expect(saying('dialog'), findsNothing);
    expect(routes.isOpen(drawings.ItemLinks.routeName(stageSet)), isFalse);
    expect(routes.isOpen(drawings.ItemLinks.routeName(figure)), isTrue);

    // A plate of the same id is the same page: still not opened twice.
    await openItem(tester.element(saying('figure page')),
        const ResourceRef(ResourceKind.plate, 'f1'));
    await tester.pumpAndSettle();
    expect(saying('figure page'), findsOneWidget);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(routes.isOpen(drawings.ItemLinks.routeName(figure)), isFalse);
    expect(saying('home'), findsOneWidget);
  });

  testWidgets(
      'with a flow\'s screen in between, the page is not returned to: the '
      'flow stays (code review)', (tester) async {
    final routes = ItemRoutes();
    await tester.pumpWidget(MaterialApp(
        navigatorObservers: [routes],
        home: const Scaffold(body: Text('home'))));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final name = drawings.ItemLinks.routeName(figure);
    navigator.push(_page(figure, 'figure page'));
    await tester.pumpAndSettle();
    expect(routes.canReturnTo(name), isTrue);
    navigator.push(_page(stageSet, 'stage set page'));
    await tester.pumpAndSettle();
    expect(routes.canReturnTo(name), isTrue, reason: 'only a page above');
    // A flow (the story maker, an editor) opened from the stage set's page.
    navigator.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('maker'))));
    await tester.pumpAndSettle();
    navigator.push(_page(stageSet, 'second stage set page'));
    await tester.pumpAndSettle();
    expect(routes.isOpen(name), isTrue);
    expect(routes.canReturnTo(name), isFalse);
    expect(routes.canReturnTo(drawings.ItemLinks.routeName(stageSet)), isTrue,
        reason: 'the upper one, with nothing above it');
  });

  testWidgets('a replaced or removed route is forgotten', (tester) async {
    final routes = ItemRoutes();
    await tester.pumpWidget(MaterialApp(
        navigatorObservers: [routes],
        home: const Scaffold(body: Text('home'))));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(_page(figure, 'figure page'));
    await tester.pumpAndSettle();
    navigator.pushReplacement(_page(stageSet, 'stage set page'));
    await tester.pumpAndSettle();
    expect(routes.isOpen(drawings.ItemLinks.routeName(figure)), isFalse);
    expect(routes.isOpen(drawings.ItemLinks.routeName(stageSet)), isTrue);
    final below = _page(figure, 'figure page');
    navigator.push(below);
    await tester.pumpAndSettle();
    navigator.push(_page(stageSet, 'second'));
    await tester.pumpAndSettle();
    navigator.removeRoute(below);
    await tester.pumpAndSettle();
    expect(routes.isOpen(drawings.ItemLinks.routeName(figure)), isFalse);
  });
}
