// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

/// Plan design-speed-check: a chooser with a tile per figure opens without a long frame.
void main() {
  var built = 0;
  setUp(() => built = 0);
  Future<void> show(WidgetTester tester, int count) => tester.pumpWidget(
        MaterialApp(
          home: SingleChildScrollView(
            child: Column(children: [
              TileWrap(
                tileSize: const Size.square(96),
                itemCount: count,
                itemBuilder: (_, i) {
                  built++;
                  return SizedBox.square(
                      key: ValueKey('tile-$i'),
                      dimension: 96,
                      child: Text('$i'));
                },
              ),
              const Text('below', key: ValueKey('below')),
            ]),
          ),
        ),
      );
  int tiles() => find
      .byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('tile-'))
      .evaluate()
      .length;
  double below(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(const ValueKey('below'))).dy;

  testWidgets('a few tiles at once, then a few in each frame; nothing moves',
      (tester) async {
    await show(tester, 100);
    expect(tiles(), TileWrap.atOnce);
    final place = below(tester);
    await tester.pump();
    expect(tiles(), TileWrap.atOnce + TileWrap.perFrame);
    await tester.pumpAndSettle();
    expect(tiles(), 100);
    expect(below(tester), place);
    expect(built, 100, reason: 'a tile that is there is not built again');
  });

  testWidgets('a filter taken away fills the new tiles in the same way',
      (tester) async {
    await show(tester, 100);
    await tester.pumpAndSettle();
    await show(tester, 3);
    await tester.pumpAndSettle();
    expect(tiles(), 3);
    await show(tester, 100);
    expect(tiles(), TileWrap.atOnce);
    await tester.pumpAndSettle();
    expect(tiles(), 100);
  });

  testWidgets('few tiles are all there at once', (tester) async {
    await show(tester, TileWrap.atOnce);
    expect(tiles(), TileWrap.atOnce);
    await tester.pumpAndSettle();
    expect(built, TileWrap.atOnce);
  });

  testWidgets('while the page draws in, fewer tiles a frame', (tester) async {
    late MediaHost host;
    await tester.pumpWidget(PictureCacheScope(
      load: () => Completer<MediaResources>().future,
      child: Builder(builder: (context) {
        host = PictureCacheScope.of(context);
        // as an element on the page does: it starts in the page's first frame
        if (!host.drawing) host.drawingStarted();
        return MaterialApp(
          home: TileWrap(
            tileSize: const Size.square(20),
            itemCount: 100,
            itemBuilder: (_, i) =>
                SizedBox.square(key: ValueKey('tile-$i'), dimension: 20),
          ),
        );
      }),
    ));
    expect(tiles(), TileWrap.atOnce);
    await tester.pump();
    expect(tiles(), TileWrap.atOnce + TileWrap.whileDrawing);
    host.drawingEnded();
    // the next frame's tiles were settled while it still drew
    await tester.pump();
    expect(tiles(), TileWrap.atOnce + 2 * TileWrap.whileDrawing);
    await tester.pump();
    expect(tiles(),
        TileWrap.atOnce + 2 * TileWrap.whileDrawing + TileWrap.perFrame);
    await tester.pumpAndSettle();
    expect(tiles(), 100);
  });

  testWidgets('another look reaches tiles that read it through the builder',
      (tester) async {
    const wrap = _Wrap();
    Future<void> look(Color color) => tester.pumpWidget(Theme(
        data: ThemeData(primaryColor: color),
        child: const Directionality(
            textDirection: TextDirection.ltr, child: wrap)));
    Set<Color?> colors() => {
          for (final e in find.byType(ColoredBox).evaluate())
            (e.widget as ColoredBox).color
        };
    await look(const Color(0xFF112233));
    await tester.pumpAndSettle();
    expect(colors(), {const Color(0xFF112233)});
    await look(const Color(0xFF445566));
    await tester.pumpAndSettle();
    expect(colors(), {const Color(0xFF445566)});
  });
}

class _Wrap extends StatelessWidget {
  const _Wrap();

  @override
  Widget build(BuildContext context) => TileWrap(
        tileSize: const Size.square(20),
        itemCount: 30,
        itemBuilder: (context, _) => ColoredBox(
            color: Theme.of(context).primaryColor,
            child: const SizedBox.square(dimension: 20)),
      );
}
