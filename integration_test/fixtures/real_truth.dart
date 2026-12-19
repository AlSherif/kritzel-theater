// SPDX-License-Identifier: AGPL-3.0-or-later
// GENERATED from test/fixtures/drawings/real/expected.json (integration tests run on the device and
// can't read the repository); test/features/drawings/real_truth_copy_test.dart checks it matches.

import '../../test/support/real_photos.dart';

/// The ground truth of the real photos (expected.json) as Dart, with the region points.
final List<TruthPhoto> realTruth = [
  TruthPhoto('family-on-meadow-sideways', 1, true, [
    (x: 0.0, y: 0.0),
    (x: 1.0, y: 0.0),
    (x: 1.0, y: 1.0),
    (x: 0.0, y: 1.0)
  ], [
    TruthActor('tallest person', (
      x0: 0.02,
      y0: 0.143,
      x1: 0.205,
      y1: 0.635
    ), (
      x: 0.12,
      y: 0.38
    ), regions: (
      head: (x: 0.093, y: 0.202),
      middle: (x: 0.091, y: 0.423),
      lower: (x: 0.095, y: 0.599)
    )),
    TruthActor('person in blue', (
      x0: 0.203,
      y0: 0.135,
      x1: 0.387,
      y1: 0.56
    ), (
      x: 0.28,
      y: 0.35
    ), regions: (
      head: (x: 0.252, y: 0.218),
      middle: (x: 0.274, y: 0.312),
      lower: (x: 0.274, y: 0.543)
    )),
    TruthActor('middle person', (
      x0: 0.385,
      y0: 0.13,
      x1: 0.545,
      y1: 0.515
    ), (
      x: 0.47,
      y: 0.37
    ), regions: (
      head: (x: 0.474, y: 0.214),
      middle: (x: 0.474, y: 0.312),
      lower: (x: 0.448, y: 0.493)
    )),
    TruthActor('second smallest', (
      x0: 0.528,
      y0: 0.2,
      x1: 0.672,
      y1: 0.503
    ), (
      x: 0.61,
      y: 0.4
    ), regions: (
      head: (x: 0.619, y: 0.266),
      middle: (x: 0.622, y: 0.334),
      lower: (x: 0.603, y: 0.48)
    )),
    TruthActor('smallest', (
      x0: 0.654,
      y0: 0.258,
      x1: 0.79,
      y1: 0.517
    ), (
      x: 0.7,
      y: 0.42
    ), regions: (
      head: (x: 0.716, y: 0.309),
      middle: (x: 0.71, y: 0.361),
      lower: (x: 0.716, y: 0.499)
    )),
  ], [
    (name: 'rainbow', seed: (x: 0.378, y: 0.077)),
    (name: 'sky scribble right', seed: (x: 0.547, y: 0.105)),
    (name: 'hill line right', seed: (x: 0.782, y: 0.505)),
    (name: 'sky scribble left', seed: (x: 0.049, y: 0.105)),
    (name: 'hill line left', seed: (x: 0.124, y: 0.61)),
  ], [
    TruthItem('sun', 'scenery', (x0: 0.705, y0: 0.0, x1: 1.0, y1: 0.41),
        (x: 0.895, y: 0.139)),
    TruthItem('rainbow with cloud', 'scenery',
        (x0: 0.275, y0: 0.0, x1: 0.48, y1: 0.2), (x: 0.36, y: 0.07)),
  ]),
  TruthPhoto('cat-by-tree-sideways', 1, true, [
    (x: 0.0, y: 0.0),
    (x: 1.0, y: 0.0),
    (x: 1.0, y: 1.0),
    (x: 0.0, y: 1.0)
  ], [
    TruthActor('cat', (
      x0: 0.58,
      y0: 0.208,
      x1: 0.843,
      y1: 0.64
    ), (
      x: 0.68,
      y: 0.38
    ), regions: (
      head: (x: 0.659, y: 0.312),
      middle: (x: 0.697, y: 0.53),
      lower: (x: 0.682, y: 0.625)
    )),
  ], [
    (name: 'ground scribble', seed: (x: 0.547, y: 0.645)),
  ], [
    TruthItem('heart top', 'prop', (x0: 0.645, y0: 0.16, x1: 0.69, y1: 0.207),
        (x: 0.668, y: 0.184)),
    TruthItem('heart left', 'prop', (x0: 0.528, y0: 0.27, x1: 0.567, y1: 0.322),
        (x: 0.547, y: 0.297)),
    TruthItem('heart right', 'prop',
        (x0: 0.793, y0: 0.266, x1: 0.835, y1: 0.318), (x: 0.814, y: 0.292)),
  ]),
  TruthPhoto('painted-owl-on-branch', 0, false, [
    (x: 0.01, y: 0.01),
    (x: 1.0, y: 0.01),
    (x: 0.962, y: 0.99),
    (x: 0.01, y: 1.0)
  ], [
    TruthActor('owl', (
      x0: 0.015,
      y0: 0.029,
      x1: 0.969,
      y1: 0.925
    ), (
      x: 0.45,
      y: 0.6
    ), regions: (
      head: (x: 0.531, y: 0.36),
      middle: (x: 0.505, y: 0.64),
      lower: (x: 0.411, y: 0.811)
    )),
  ], [], [
    TruthItem('heart top left', 'prop', (x0: 0.07, y0: 0.09, x1: 0.3, y1: 0.27),
        (x: 0.19, y: 0.18)),
    TruthItem('heart bottom left', 'prop',
        (x0: 0.08, y0: 0.72, x1: 0.3, y1: 0.89), (x: 0.19, y: 0.8)),
    TruthItem('large heart', 'prop', (x0: 0.66, y0: 0.01, x1: 1.0, y1: 0.31),
        (x: 0.85, y: 0.1)),
    TruthItem('pink leaf', 'scenery', (x0: 0.58, y0: 0.69, x1: 0.91, y1: 0.93),
        (x: 0.72, y: 0.82)),
    TruthItem('spider', 'prop', (x0: 0.03, y0: 0.0, x1: 0.21, y1: 0.2),
        (x: 0.135, y: 0.075)),
    TruthItem('branch', 'scenery', (x0: 0.02, y0: 0.84, x1: 0.96, y1: 0.97),
        (x: 0.3, y: 0.893)),
  ]),
  TruthPhoto('pencil-princesses-sideways', 1, false, [
    (x: 0.0, y: 0.0),
    (x: 1.0, y: 0.049),
    (x: 0.96, y: 0.97),
    (x: 0.0, y: 1.0)
  ], [
    TruthActor('princess left', (
      x0: 0.0,
      y0: 0.51,
      x1: 0.2,
      y1: 0.985
    ), (
      x: 0.08,
      y: 0.62
    ), regions: (
      head: (x: 0.066, y: 0.657),
      middle: (x: 0.034, y: 0.777),
      lower: (x: 0.049, y: 0.975)
    )),
    TruthActor('princess with star', (
      x0: 0.135,
      y0: 0.445,
      x1: 0.395,
      y1: 0.99
    ), (
      x: 0.28,
      y: 0.66
    ), regions: (
      head: (x: 0.289, y: 0.517),
      middle: (x: 0.288, y: 0.65),
      lower: (x: 0.308, y: 0.979)
    )),
    TruthActor('child', (
      x0: 0.375,
      y0: 0.69,
      x1: 0.495,
      y1: 1.0
    ), (
      x: 0.43,
      y: 0.77
    ), regions: (
      head: (x: 0.444, y: 0.777),
      middle: (x: 0.442, y: 0.876),
      lower: (x: 0.433, y: 0.984)
    )),
    TruthActor('large princess', (
      x0: 0.46,
      y0: 0.25,
      x1: 0.78,
      y1: 1.0
    ), (
      x: 0.6,
      y: 0.42
    ), regions: (
      head: (x: 0.574, y: 0.389),
      middle: (x: 0.561, y: 0.577),
      lower: (x: 0.539, y: 0.967)
    )),
    TruthActor('princess with glasses', (
      x0: 0.71,
      y0: 0.17,
      x1: 1.0,
      y1: 0.975
    ), (
      x: 0.8,
      y: 0.33
    ), regions: (
      head: (x: 0.832, y: 0.34),
      middle: (x: 0.823, y: 0.515),
      lower: (x: 0.922, y: 0.958)
    )),
  ], [], [
    TruthItem('picture frame', 'prop', (x0: 0.012, y0: 0.137, x1: 0.2, y1: 0.3),
        (x: 0.088, y: 0.205)),
    TruthItem('cupcake', 'prop', (x0: 0.18, y0: 0.1, x1: 0.295, y1: 0.24),
        (x: 0.239, y: 0.16)),
    TruthItem('flower pot', 'prop', (x0: 0.336, y0: 0.07, x1: 0.41, y1: 0.17),
        (x: 0.36, y: 0.142)),
    TruthItem('squiggle', 'prop', (x0: 0.395, y0: 0.205, x1: 0.45, y1: 0.255),
        (x: 0.422, y: 0.23)),
    TruthItem('tick mark', 'prop', (x0: 0.088, y0: 0.378, x1: 0.243, y1: 0.48),
        (x: 0.2, y: 0.414)),
    TruthItem('tree', 'scenery', (x0: 0.72, y0: 0.0, x1: 1.0, y1: 0.18),
        (x: 0.888, y: 0.125)),
    TruthItem('wavy line', 'scenery', (x0: 0.355, y0: 0.0, x1: 0.69, y1: 0.06),
        (x: 0.478, y: 0.027)),
  ]),
  TruthPhoto('animals-in-enclosures', 0, false, [
    (x: 0.0, y: 0.0),
    (x: 1.0, y: 0.052),
    (x: 1.0, y: 0.985),
    (x: 0.0, y: 1.0)
  ], [
    TruthActor('bunny', (
      x0: 0.197,
      y0: 0.238,
      x1: 0.298,
      y1: 0.367
    ), (
      x: 0.25,
      y: 0.31
    ), regions: (
      head: (x: 0.24, y: 0.296),
      middle: (x: 0.215, y: 0.32),
      lower: (x: 0.236, y: 0.353)
    )),
    TruthActor('frog', (
      x0: 0.335,
      y0: 0.25,
      x1: 0.449,
      y1: 0.452
    ), (
      x: 0.385,
      y: 0.31
    ), regions: (
      head: (x: 0.371, y: 0.289),
      middle: (x: 0.394, y: 0.393),
      lower: (x: 0.389, y: 0.431)
    )),
    TruthActor('owl', (
      x0: 0.49,
      y0: 0.223,
      x1: 0.638,
      y1: 0.459
    ), (
      x: 0.535,
      y: 0.3
    ), regions: (
      head: (x: 0.554, y: 0.303),
      middle: (x: 0.568, y: 0.403),
      lower: (x: 0.545, y: 0.445)
    )),
    TruthActor('red bird left', (
      x0: 0.746,
      y0: 0.451,
      x1: 0.819,
      y1: 0.593
    ), (
      x: 0.77,
      y: 0.52
    ), regions: (
      head: (x: 0.766, y: 0.506),
      middle: (x: 0.782, y: 0.54),
      lower: (x: 0.78, y: 0.578)
    )),
    TruthActor('red bird right', (
      x0: 0.864,
      y0: 0.46,
      x1: 0.93,
      y1: 0.608
    ), (
      x: 0.887,
      y: 0.53
    ), regions: (
      head: (x: 0.884, y: 0.513),
      middle: (x: 0.897, y: 0.553),
      lower: (x: 0.887, y: 0.596)
    )),
  ], [
    (name: 'big fence', seed: (x: 0.4, y: 0.495)),
    (name: 'box', seed: (x: 0.25, y: 0.39)),
    (name: 'enclosure ground', seed: (x: 0.4, y: 0.44)),
    (name: 'house', seed: (x: 0.84, y: 0.53)),
    (name: 'small fence', seed: (x: 0.84, y: 0.618)),
  ], [
    TruthItem('sun', 'scenery', (x0: 0.022, y0: 0.0, x1: 0.105, y1: 0.098),
        (x: 0.063, y: 0.045)),
    TruthItem('box', 'prop', (x0: 0.2, y0: 0.345, x1: 0.305, y1: 0.44),
        (x: 0.25, y: 0.39)),
    TruthItem('big fence', 'scenery',
        (x0: 0.155, y0: 0.345, x1: 0.68, y1: 0.515), (x: 0.4, y: 0.495)),
    TruthItem('small fence', 'scenery',
        (x0: 0.725, y0: 0.525, x1: 0.955, y1: 0.64), (x: 0.84, y: 0.618)),
    TruthItem('house', 'scenery', (x0: 0.81, y0: 0.43, x1: 0.87, y1: 0.6),
        (x: 0.84, y: 0.53)),
  ]),
  TruthPhoto('girl-in-her-room', 0, true, [
    (x: 0.0, y: 0.0),
    (x: 1.0, y: 0.0),
    (x: 1.0, y: 1.0),
    (x: 0.0, y: 1.0)
  ], [
    TruthActor('girl', (
      x0: 0.444,
      y0: 0.361,
      x1: 0.64,
      y1: 0.65
    ), (
      x: 0.52,
      y: 0.55
    ), regions: (
      head: (x: 0.531, y: 0.44),
      middle: (x: 0.522, y: 0.497),
      lower: (x: 0.489, y: 0.629)
    )),
  ], [
    (name: 'TV', seed: (x: 0.377, y: 0.467)),
    (name: 'toy', seed: (x: 0.458, y: 0.547)),
  ], [
    TruthItem('ceiling lamp', 'scenery',
        (x0: 0.42, y0: 0.0, x1: 0.535, y1: 0.145), (x: 0.476, y: 0.104)),
    TruthItem('window left', 'scenery',
        (x0: 0.195, y0: 0.21, x1: 0.3, y1: 0.31), (x: 0.249, y: 0.264)),
    TruthItem('window right', 'scenery',
        (x0: 0.497, y0: 0.2, x1: 0.61, y1: 0.283), (x: 0.555, y: 0.258)),
    TruthItem('wardrobe', 'scenery',
        (x0: 0.745, y0: 0.272, x1: 0.985, y1: 0.503), (x: 0.862, y: 0.409)),
    TruthItem('chest of drawers', 'scenery',
        (x0: 0.73, y0: 0.472, x1: 0.98, y1: 0.59), (x: 0.79, y: 0.488)),
    TruthItem('clothes rack', 'scenery',
        (x0: 0.09, y0: 0.41, x1: 0.21, y1: 0.635), (x: 0.182, y: 0.453)),
    TruthItem('bed', 'scenery', (x0: 0.13, y0: 0.51, x1: 0.315, y1: 0.62),
        (x: 0.249, y: 0.541)),
    TruthItem('door', 'scenery', (x0: 0.0, y0: 0.38, x1: 0.065, y1: 0.645),
        (x: 0.01, y: 0.456)),
    TruthItem('bedside lamp', 'scenery',
        (x0: 0.0, y0: 0.53, x1: 0.105, y1: 0.65), (x: 0.066, y: 0.55)),
    TruthItem('TV', 'scenery', (x0: 0.31, y0: 0.44, x1: 0.44, y1: 0.6),
        (x: 0.373, y: 0.478)),
    TruthItem('chair', 'scenery', (x0: 0.655, y0: 0.47, x1: 0.722, y1: 0.58),
        (x: 0.669, y: 0.52)),
    TruthItem('box on the floor', 'prop',
        (x0: 0.59, y0: 0.56, x1: 0.652, y1: 0.618), (x: 0.621, y: 0.597)),
    TruthItem('toy', 'prop', (x0: 0.435, y0: 0.52, x1: 0.485, y1: 0.57),
        (x: 0.458, y: 0.547)),
  ]),
];
