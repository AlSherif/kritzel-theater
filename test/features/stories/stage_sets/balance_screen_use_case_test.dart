// SPDX-License-Identifier: AGPL-3.0-or-later

// "Balance sizes" for one screen as a use case (plan figure-balancing; review "Lights & stage"
// H7): the picture it balances into, the huge size class it reads through the catalog and the
// figures it leaves as they stand.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart'
    show FigureDescription, DescriptionSource;
import 'package:kritzel_theater/features/stories/stage_sets/domain/balance_figures.dart'
    show BalanceTuning;
import 'package:kritzel_theater/features/stories/stage_sets/domain/balance_screen_use_case.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

/// A catalog that knows only size classes.
class _Catalog implements FigureCatalog {
  _Catalog([this.sizes = const {}]);

  final Map<String, SizeClass> sizes;

  @override
  Future<FigureMetadata?> figureMetadata(FigureId id) async =>
      switch (sizes[id.value]) {
        final size? => FigureMetadata(
            description: FigureDescription(
                sizeClass: size, source: DescriptionSource.ai)),
        null => null,
      };

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Figure _figure(String id, PixelBox box, {PlateRecipe? plate}) => Figure(
      id: FigureId(id),
      drawing: const DrawingId('d'),
      defaultRole: DefaultRole.actor,
      box: box,
      createdAt: DateTime.utc(2026, 12, 28),
      plate: plate,
    );

PlacedFigure _placed(String figure, double x, double scale,
        {StageRole role = StageRole.actor}) =>
    PlacedFigure(
      id: PlacedFigureId('placed-$figure'),
      figure: FigureRef(figure),
      x: x,
      y: 0.9,
      scale: scale,
      role: role,
      makesSounds: role == StageRole.actor,
    );

double _height(PlacedFigure f) => f.scale * StageFrame.figureHeightShare;

void main() {
  final mia = _figure('mia', PixelBox(x: 0, y: 0, width: 100, height: 200));
  // A square plate: contained in the 16:9 stage it leaves paper at both sides.
  final plate = _figure('plate', PixelBox(x: 0, y: 0, width: 900, height: 900),
      plate: const AllCutOutsRemoved());
  final figures = {mia.id: mia, plate.id: plate};

  test('a paper screen balances into the whole stage', () async {
    final [balanced] = await BalanceScreen(_Catalog())(
        StageScreen(
            base: const PaperScreenBase(SolidFill(0xFF88CC66)),
            figures: [_placed('mia', 0.02, 2.6)]),
        figures);
    expect(_height(balanced), closeTo(BalanceTuning.maxHeight, 1e-9));
    // Inside the stage, near the left edge where it stood.
    expect(balanced.x, lessThan(0.2));
  });

  test('a plate screen balances into the plate\'s contained rectangle',
      () async {
    final picture = containedInFlat(900, 900);
    expect(picture.left, greaterThan(0.1));
    final [balanced] = await BalanceScreen(_Catalog())(
        StageScreen(
            base: const PlateScreenBase(FigureRef('plate')),
            figures: [_placed('mia', 0.02, 2.6)]),
        figures);
    expect(balanced.x, greaterThan(picture.left));
    expect(balanced.x, lessThan(picture.right));
  });

  test('a huge figure, read through the catalog, may stand taller', () async {
    // A house drawn as tall as the stage beside a mouse and a cat (balance_figures_test's case).
    final cast = {
      for (final (id, w) in [('house', 60), ('mouse', 80), ('cat', 80)])
        FigureId(id): _figure(id, PixelBox(x: 0, y: 0, width: w, height: 100)),
    };
    double scale(double height) => height / StageFrame.figureHeightShare;
    final screen = StageScreen(
        base: const PaperScreenBase(SolidFill(0xFF88CC66)),
        figures: [
          _placed('house', 0.3, scale(1.0)),
          _placed('mouse', 0.7, scale(0.1)),
          _placed('cat', 0.8, scale(0.15)),
        ]);
    final [plain, ..._] = await BalanceScreen(_Catalog())(screen, cast);
    final [huge, ...others] =
        await BalanceScreen(_Catalog({'house': SizeClass.huge}))(screen, cast);
    expect(_height(plain), lessThanOrEqualTo(BalanceTuning.maxHeight + 1e-9));
    expect(_height(huge), greaterThan(BalanceTuning.maxHeight));
    expect(_height(huge), lessThanOrEqualTo(BalanceTuning.maxHugeHeight));
    for (final f in others) {
      expect(_height(f), lessThanOrEqualTo(BalanceTuning.maxHeight + 1e-9));
    }
  });

  test('a figure gone from the library stays as it stands', () async {
    final gone = _placed('gone', 0.02, 2.6);
    final [mia2, stays] = await BalanceScreen(_Catalog())(
        StageScreen(
            base: const PaperScreenBase(SolidFill(0xFF88CC66)),
            figures: [_placed('mia', 0.5, 2.6), gone]),
        figures);
    expect(_height(mia2), closeTo(BalanceTuning.maxHeight, 1e-9));
    expect(identical(stays, gone), isTrue);
  });
}
