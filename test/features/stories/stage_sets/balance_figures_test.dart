// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show StageFrame;
import 'package:kritzel_theater/features/stories/script/script.dart'
    show FigureRef;
import 'package:kritzel_theater/features/stories/stage_sets/domain/balance_figures.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_flats.dart'
    show PictureArea;

const _stage = (left: 0.0, top: 0.0, right: 1.0, bottom: 1.0);

PictureArea _picture(double left, double right) =>
    (left: left, top: 0.0, right: right, bottom: 1.0);

BalanceFigure _f(String id, double x, double y, double height, double aspect,
        {BalanceKind kind = BalanceKind.actor, bool huge = false}) =>
    (
      id: PlacedFigureId(id),
      x: x,
      y: y,
      height: height,
      aspect: aspect,
      kind: kind,
      huge: huge,
    );

const _prop = BalanceKind.prop;

/// The lights round's five sample sets (its report, section 6): the made-up sample pack's
/// first screens as placed before this plan (x, y, height, the sprite's aspect, actor or prop)
/// and the picture's rectangle; the balanced heights of its table (`tools/balance.py`).
final _sets = <String,
    ({
  PictureArea picture,
  List<BalanceFigure> figures,
  List<double> balanced
})>{
  'elephant': (
    picture: _picture(0.277372, 0.722628),
    figures: [
      _f('0', 0.516651, 0.896188, 0.703163, 0.933103),
      _f('2', 0.363139, 0.486618, 0.381995, 0.326964, kind: _prop),
      _f('3', 0.468066, 0.273317, 0.262774, 0.413580, kind: _prop),
      _f('1', 0.658075, 0.233577, 0.201135, 0.665323, kind: _prop),
    ],
    balanced: [0.4600, 0.2499, 0.1719, 0.1316],
  ),
  'robots': (
    picture: _picture(0.140093, 0.859907),
    figures: [
      _f('0', 0.236745, 0.798762, 0.692466, 0.463487),
      _f('2', 0.558920, 0.798762, 0.569659, 0.465580),
      _f('1', 0.408572, 0.803922, 0.553148, 0.483209),
      _f('4', 0.807953, 0.721362, 0.521156, 0.354455, kind: _prop),
      _f('3', 0.679083, 0.799794, 0.244582, 1.067511),
    ],
    balanced: [0.4600, 0.4600, 0.4560, 0.4394, 0.2794],
  ),
  'kitchen': (
    picture: _picture(0.286363, 0.713637),
    figures: [
      _f('0', 0.530267, 0.899308, 0.453115, 0.611111),
      _f('1', 0.641067, 0.885463, 0.143486, 0.885965),
      _f('2', 0.428139, 0.726872, 0.147892, 0.685106, kind: _prop),
      _f('9', 0.524780, 0.239144, 0.110132, 0.954286, kind: _prop),
      _f('12', 0.635050, 0.953430, 0.039648, 1.873016, kind: _prop),
    ],
    balanced: [0.3600, 0.1806, 0.1479, 0.1101, 0.0396],
  ),
  'tanks': (
    picture: _picture(0.116149, 0.883851),
    figures: [
      _f('0', 0.219733, 0.917249, 0.432401, 0.754717),
      _f('3', 0.534091, 0.961538, 0.242424, 1.331731),
      _f('1', 0.429524, 0.602564, 0.177156, 1.710526),
      _f('2', 0.362981, 0.822844, 0.088578, 2.381579),
      _f('7', 0.716674, 0.678322, 0.079254, 1.911765),
      _f('8', 0.827797, 0.825175, 0.073427, 2.047619),
    ],
    balanced: [0.3204, 0.2264, 0.1876, 0.1238, 0.1190, 0.1190],
  ),
  'knights': (
    picture: _picture(0.092575, 0.907425),
    figures: [
      _f('3', 0.764220, 0.822018, 0.424771, 1.198704),
      _f('0', 0.241972, 0.828440, 0.546789, 0.615772),
      _f('1', 0.412787, 0.799083, 0.473394, 0.606589),
      _f('2', 0.559088, 0.793578, 0.352294, 0.614583),
    ],
    balanced: [0.3713, 0.3934, 0.3934, 0.3319],
  ),
};

double _width(BalanceFigure f) => f.height * f.aspect / StageFrame.aspectRatio;

/// Every actor and prop of [out] inside [picture] with the margins and the headroom.
void _expectInside(List<BalanceFigure> out, PictureArea picture) {
  for (final f in out) {
    if (f.kind == BalanceKind.scenery) continue;
    final half = _width(f) / 2;
    final wide = 2 * half > picture.right - picture.left - 0.04;
    if (!wide) {
      expect(f.x - half, greaterThanOrEqualTo(picture.left + 0.02 - 1e-9),
          reason: '${f.id.value} left');
      expect(f.x + half, lessThanOrEqualTo(picture.right - 0.02 + 1e-9),
          reason: '${f.id.value} right');
    }
    expect(f.y, lessThanOrEqualTo(picture.bottom - 0.02 + 1e-9),
        reason: '${f.id.value} foot');
    expect(f.y - f.height, greaterThanOrEqualTo(picture.top + 0.05 - 1e-9),
        reason: '${f.id.value} head');
  }
}

void _expectSame(List<BalanceFigure> a, List<BalanceFigure> b) {
  for (var i = 0; i < a.length; i++) {
    expect(b[i].x, closeTo(a[i].x, 0.005), reason: '${a[i].id.value} x');
    expect(b[i].y, closeTo(a[i].y, 0.005), reason: '${a[i].id.value} y');
    expect(b[i].height, closeTo(a[i].height, 0.005),
        reason: '${a[i].id.value} height');
  }
}

void main() {
  group('the lights round\'s sample sets', () {
    for (final MapEntry(key: name, value: set) in _sets.entries) {
      test('$name: within ±0.01 of its table, inside, stable', () {
        final out = balanceFigures(set.figures, set.picture);
        expect(
            [for (final f in out) f.id], [for (final f in set.figures) f.id]);
        for (final (i, f) in out.indexed) {
          expect(f.height, closeTo(set.balanced[i], 0.01), reason: f.id.value);
        }
        _expectInside(out, set.picture);
        _expectSame(out, balanceFigures(out, set.picture));
      });
    }
  });

  test('a cast of one: up to the largest height, inside the picture', () {
    final out = balanceFigures([_f('a', 0.5, 0.99, 0.9, 0.5)], _stage);
    expect(out.single.height, closeTo(0.46, 1e-9));
    _expectInside(out, _stage);
    final small = balanceFigures([_f('a', 0.5, 0.9, 0.05, 0.5)], _stage);
    expect(small.single.height, closeTo(0.20, 1e-9));
  });

  test('without actors nothing changes', () {
    final figures = [
      _f('p', 0.0, 0.1, 0.9, 1.0, kind: _prop),
      _f('s', 0.5, 0.2, 0.02, 1.0, kind: BalanceKind.scenery),
    ];
    expect(identical(balanceFigures(figures, _stage), figures), isTrue);
    expect(balanceFigures(const [], _stage), isEmpty);
  });

  test('a huge actor may stand up to 0.80 of the stage', () {
    final out = balanceFigures([
      _f('house', 0.3, 0.95, 1.0, 0.6, huge: true),
      _f('mouse', 0.7, 0.95, 0.1, 0.8),
      _f('cat', 0.8, 0.95, 0.15, 0.8),
    ], _stage);
    expect(out[0].height, greaterThan(0.46));
    expect(out[0].height, lessThanOrEqualTo(0.80));
    for (final f in out.skip(1)) {
      expect(f.height, inInclusiveRange(0.14, 0.46));
    }
    // Not counted in the spread.
    expect(out[1].height * 3, greaterThanOrEqualTo(out[2].height - 1e-9));
    _expectInside(out, _stage);
    _expectSame(out, balanceFigures(out, _stage));
  });

  test('a row wider than the picture shrinks to 78 % of its width', () {
    final row = [
      for (var i = 0; i < 6; i++) _f('$i', 0.1 + 0.15 * i, 0.9, 0.4, 1.5),
    ];
    final out = balanceFigures(row, _stage);
    final width = out.fold(0.0, (sum, f) => sum + _width(f));
    expect(width, lessThanOrEqualTo(0.78 + 1e-6));
    for (final f in out) {
      expect(f.height, greaterThanOrEqualTo(0.12 - 1e-9));
    }
    _expectInside(out, _stage);
    // Neighbours overlap by at most 15 % of the narrower one.
    final sorted = [...out]..sort((a, b) => a.x.compareTo(b.x));
    for (var i = 0; i + 1 < sorted.length; i++) {
      final a = sorted[i], b = sorted[i + 1];
      final need = (_width(a) + _width(b)) / 2 -
          0.15 * (_width(a) < _width(b) ? _width(a) : _width(b));
      expect(b.x - a.x, greaterThanOrEqualTo(need - 1e-3));
    }
    _expectSame(out, balanceFigures(out, _stage));
  });

  test('a tall picture (43 % of the stage width)', () {
    final picture = _picture(0.285, 0.715);
    final out = balanceFigures([
      _f('a', 0.1, 0.9, 0.7, 0.8),
      _f('b', 0.5, 0.88, 0.3, 1.2),
      _f('c', 0.9, 0.85, 0.2, 0.9),
    ], picture);
    final row = out.fold(0.0, (sum, f) => sum + _width(f));
    expect(row, lessThanOrEqualTo(0.78 * 0.43 + 1e-6));
    _expectInside(out, picture);
    _expectSame(out, balanceFigures(out, picture));
  });

  test('props are never enlarged and never shrunk under 6 %', () {
    final out = balanceFigures([
      _f('giant', 0.5, 0.95, 0.95, 0.5),
      _f('ball', 0.2, 0.95, 0.07, 1.0, kind: _prop),
      _f('crumb', 0.7, 0.95, 0.03, 1.0, kind: _prop),
      _f('tree', 0.8, 0.6, 0.5, 0.5, kind: _prop),
    ], _stage);
    expect(out[1].height, inInclusiveRange(0.06, 0.07));
    expect(out[2].height, 0.03);
    expect(out[3].height, lessThan(0.5));
    final grown = balanceFigures([
      _f('tiny', 0.5, 0.95, 0.05, 0.5),
      _f('box', 0.2, 0.95, 0.1, 1.0, kind: _prop),
    ], _stage);
    expect(grown[0].height, greaterThan(0.05));
    expect(grown[1].height, 0.1);
  });

  test('scenery is left as it stands', () {
    final tree = _f('tree', 0.0, 0.3, 1.2, 0.5, kind: BalanceKind.scenery);
    final out =
        balanceFigures([_f('a', 0.5, 0.9, 0.9, 0.5), tree], _picture(0.2, 0.8));
    expect(out[1], tree);
  });

  test('an already balanced cast keeps its sizes', () {
    final cast = [
      _f('a', 0.3, 0.9, 0.40, 0.5),
      _f('b', 0.6, 0.9, 0.16, 0.6),
    ];
    final out = balanceFigures(cast, _stage);
    expect([for (final f in out) f.height], [0.40, 0.16]);
  });

  test('placeFigures: only inside the picture, the heights kept', () {
    final picture = _picture(0.285, 0.715);
    final out = placeFigures([
      _f('a', 0.05, 0.99, 0.6, 0.5),
      _f('b', 0.9, 0.3, 0.3, 0.8, kind: _prop),
      _f('s', 0.0, 0.2, 0.9, 1.0, kind: BalanceKind.scenery),
    ], picture);
    expect([for (final f in out) f.height], [0.6, 0.3, 0.9]);
    _expectInside(out.take(2).toList(), picture);
    expect(out[2].x, 0.0, reason: 'scenery stays');
  });

  group('balancePlacedFigures', () {
    PlacedFigure placed(String id, StageRole role, double scale) =>
        PlacedFigure(
          id: PlacedFigureId(id),
          figure: FigureRef('figure-$id'),
          x: 0.5,
          y: 0.9,
          scale: scale,
          role: role,
          makesSounds: role == StageRole.actor,
        );

    test('roles decide the kind; a gone figure and scenery stay', () {
      final figures = [
        placed('actor', StageRole.actor, 2.5),
        placed('prop', StageRole.movable, 1.5),
        placed('fixed', StageRole.fixed, 2.0),
        placed('gone', StageRole.actor, 2.8),
      ];
      final out = balancePlacedFigures(figures, _stage,
          aspectOf: (f) => f.id.value == 'gone' ? null : 0.5);
      expect([for (final f in out) f.id], [for (final f in figures) f.id]);
      expect(out[0].scale * 0.35, closeTo(0.46, 1e-6));
      expect(out[1].scale, lessThan(1.5));
      expect(identical(out[2], figures[2]), isTrue);
      expect(identical(out[3], figures[3]), isTrue);
    });

    test('a new scale stays in the figure\'s range', () {
      final out = balancePlacedFigures([
        placed('a', StageRole.actor, 2.0),
        placed('b', StageRole.movable, 0.1),
      ], _stage, aspectOf: (_) => 0.5);
      final (min, _) = PlacedFigure.scaleRange(true);
      expect(out[1].scale, greaterThanOrEqualTo(min));
    });

    test('a huge one by its size class', () {
      final out = balancePlacedFigures([
        placed('house', StageRole.actor, 2.8),
        placed('mouse', StageRole.actor, 0.4),
      ], _stage, aspectOf: (_) => 0.5, hugeOf: (f) => f.id.value == 'house');
      expect(out[0].scale * 0.35, greaterThan(0.46));
    });
  });
}
