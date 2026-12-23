// SPDX-License-Identifier: AGPL-3.0-or-later
// GENERATED from six photos of test/fixtures/drawings/photos/expected.json (integration tests run on the device
// and can't read the repository); test/features/drawings/photo_truth_copy_test.dart checks it matches.

import '../../test/support/test_photos.dart';

/// The ground truth of the six device photos (expected.json) as Dart, with the region points.
final List<TruthPhoto> photoTruth = [
  TruthPhoto('knights-and-dragon-sideways', 1, true, [
    (x: 0.0, y: 0.0),
    (x: 1.0, y: 0.0),
    (x: 1.0, y: 1.0),
    (x: 0.0, y: 1.0)
  ], [
    TruthActor('tall knight', (
      x0: 0.081,
      y0: 0.284,
      x1: 0.323,
      y1: 0.822
    ), (
      x: 0.208,
      y: 0.584
    ), regions: (
      head: (x: 0.209, y: 0.355),
      middle: (x: 0.164, y: 0.567),
      lower: (x: 0.189, y: 0.798)
    )),
    TruthActor('knight with the yellow shield', (
      x0: 0.295,
      y0: 0.324,
      x1: 0.504,
      y1: 0.795
    ), (
      x: 0.399,
      y: 0.591
    ), regions: (
      head: (x: 0.406, y: 0.388),
      middle: (x: 0.359, y: 0.569),
      lower: (x: 0.386, y: 0.769)
    )),
    TruthActor('small knight', (
      x0: 0.486,
      y0: 0.43,
      x1: 0.654,
      y1: 0.791
    ), (
      x: 0.569,
      y: 0.638
    ), regions: (
      head: (x: 0.576, y: 0.479),
      middle: (x: 0.542, y: 0.618),
      lower: (x: 0.585, y: 0.771)
    )),
    TruthActor('dragon', (
      x0: 0.596,
      y0: 0.392,
      x1: 1.0,
      y1: 0.823
    ), (
      x: 0.839,
      y: 0.675
    ), regions: (
      head: (x: 0.725, y: 0.427),
      middle: (x: 0.842, y: 0.603),
      lower: (x: 0.783, y: 0.801)
    )),
  ], [
    (name: 'sky scribble between the knights', seed: (x: 0.299, y: 0.24)),
    (name: 'sky scribble top', seed: (x: 0.497, y: 0.065)),
    (name: 'hill line', seed: (x: 0.314, y: 0.773)),
    (name: 'hill line under the dragon', seed: (x: 0.726, y: 0.758)),
  ], [
    TruthItem('tower with a flag', 'scenery',
        (x0: 0.0, y0: 0.351, x1: 0.116, y1: 0.863), (x: 0.05, y: 0.607)),
    TruthItem('sun', 'scenery', (x0: 0.828, y0: 0.0, x1: 1.0, y1: 0.243),
        (x: 0.941, y: 0.065)),
  ]),
  TruthPhoto('dog-on-a-rug-sideways', 3, true, [
    (x: 0.0, y: 0.0),
    (x: 1.0, y: 0.0),
    (x: 1.0, y: 1.0),
    (x: 0.0, y: 1.0)
  ], [
    TruthActor('dog', (
      x0: 0.23,
      y0: 0.252,
      x1: 0.745,
      y1: 0.701
    ), (
      x: 0.494,
      y: 0.496
    ), regions: (
      head: (x: 0.336, y: 0.296),
      middle: (x: 0.509, y: 0.488),
      lower: (x: 0.44, y: 0.674)
    )),
  ], [
    (name: 'rug scribble', seed: (x: 0.267, y: 0.697)),
  ], [
    TruthItem('ball', 'prop', (x0: 0.858, y0: 0.596, x1: 0.964, y1: 0.719),
        (x: 0.911, y: 0.659)),
    TruthItem('bone', 'prop', (x0: 0.039, y0: 0.263, x1: 0.217, y1: 0.35),
        (x: 0.186, y: 0.306)),
    TruthItem('bowl', 'prop', (x0: 0.751, y0: 0.809, x1: 0.899, y1: 0.924),
        (x: 0.831, y: 0.876)),
  ]),
  TruthPhoto('painted-elephant-with-balloons', 0, false, [
    (x: 0.11, y: 0.0),
    (x: 0.912, y: 0.0),
    (x: 0.959, y: 0.977),
    (x: 0.138, y: 1.0)
  ], [
    TruthActor('elephant', (
      x0: 0.138,
      y0: 0.22,
      x1: 0.934,
      y1: 0.842
    ), (
      x: 0.465,
      y: 0.566
    ), regions: (
      head: (x: 0.724, y: 0.383),
      middle: (x: 0.478, y: 0.524),
      lower: (x: 0.37, y: 0.806)
    )),
  ], [], [
    TruthItem('red balloon', 'prop',
        (x0: 0.749, y0: 0.042, x1: 0.947, y1: 0.261), (x: 0.848, y: 0.151)),
    TruthItem('yellow balloon', 'prop',
        (x0: 0.1, y0: 0.107, x1: 0.269, y1: 0.482), (x: 0.183, y: 0.194)),
    TruthItem('blue balloon', 'prop',
        (x0: 0.335, y0: 0.02, x1: 0.492, y1: 0.288), (x: 0.412, y: 0.097)),
    TruthItem('brown ground', 'scenery',
        (x0: 0.044, y0: 0.778, x1: 0.96, y1: 0.867), (x: 0.506, y: 0.823)),
    TruthItem('green bush', 'scenery',
        (x0: 0.076, y0: 0.642, x1: 0.23, y1: 0.847), (x: 0.196, y: 0.733)),
    TruthItem('sun', 'scenery', (x0: 0.554, y0: 0.0, x1: 0.845, y1: 0.13),
        (x: 0.695, y: 0.022)),
    TruthItem('bird', 'prop', (x0: 0.069, y0: 0.02, x1: 0.228, y1: 0.079),
        (x: 0.144, y: 0.057)),
  ]),
  TruthPhoto('pencil-robots-sideways', 1, false, [
    (x: 0.138, y: 0.0),
    (x: 1.0, y: 0.0),
    (x: 0.932, y: 1.0),
    (x: 0.088, y: 1.0)
  ], [
    TruthActor('big robot', (
      x0: 0.0,
      y0: 0.115,
      x1: 0.318,
      y1: 0.812
    ), (
      x: 0.124,
      y: 0.483
    ), regions: (
      head: (x: 0.126, y: 0.211),
      middle: (x: 0.168, y: 0.518),
      lower: (x: 0.07, y: 0.798)
    )),
    TruthActor('round robot', (
      x0: 0.238,
      y0: 0.242,
      x1: 0.503,
      y1: 0.813
    ), (
      x: 0.359,
      y: 0.575
    ), regions: (
      head: (x: 0.364, y: 0.31),
      middle: (x: 0.373, y: 0.537),
      lower: (x: 0.341, y: 0.784)
    )),
    TruthActor('alien', (
      x0: 0.46,
      y0: 0.228,
      x1: 0.684,
      y1: 0.809
    ), (
      x: 0.577,
      y: 0.424
    ), regions: (
      head: (x: 0.574, y: 0.334),
      middle: (x: 0.598, y: 0.622),
      lower: (x: 0.558, y: 0.776)
    )),
    TruthActor('robot dog', (
      x0: 0.631,
      y0: 0.544,
      x1: 0.843,
      y1: 0.804
    ), (
      x: 0.736,
      y: 0.69
    ), regions: (
      head: (x: 0.803, y: 0.587),
      middle: (x: 0.736, y: 0.654),
      lower: (x: 0.747, y: 0.784)
    )),
  ], [], [
    TruthItem('rocket', 'scenery', (x0: 0.822, y0: 0.192, x1: 1.0, y1: 0.732),
        (x: 0.916, y: 0.58)),
    TruthItem('planet with a ring', 'scenery',
        (x0: 0.322, y0: 0.061, x1: 0.497, y1: 0.202), (x: 0.418, y: 0.129)),
    TruthItem('star left', 'prop', (x0: 0.0, y0: 0.047, x1: 0.072, y1: 0.171),
        (x: 0.027, y: 0.111)),
    TruthItem('star middle', 'prop',
        (x0: 0.638, y0: 0.102, x1: 0.714, y1: 0.195), (x: 0.674, y: 0.149)),
    TruthItem('star right', 'prop',
        (x0: 0.762, y0: 0.253, x1: 0.825, y1: 0.339), (x: 0.795, y: 0.297)),
    TruthItem('flag', 'prop', (x0: 0.241, y0: 0.675, x1: 0.298, y1: 0.811),
        (x: 0.263, y: 0.703)),
  ]),
  TruthPhoto('sea-animals-in-tanks', 0, false, [
    (x: 0.0, y: 0.028),
    (x: 1.0, y: 0.059),
    (x: 1.0, y: 1.0),
    (x: 0.0, y: 1.0)
  ], [
    TruthActor('octopus', (
      x0: 0.027,
      y0: 0.463,
      x1: 0.258,
      y1: 0.902
    ), (
      x: 0.146,
      y: 0.574
    ), regions: (
      head: (x: 0.139, y: 0.489),
      middle: (x: 0.188, y: 0.642),
      lower: (x: 0.049, y: 0.862)
    )),
    TruthActor('striped fish', (
      x0: 0.295,
      y0: 0.402,
      x1: 0.529,
      y1: 0.599
    ), (
      x: 0.382,
      y: 0.514
    ), regions: (
      head: (x: 0.337, y: 0.471),
      middle: (x: 0.416, y: 0.503),
      lower: (x: 0.382, y: 0.581)
    )),
    TruthActor('starfish', (
      x0: 0.243,
      y0: 0.704,
      x1: 0.413,
      y1: 0.809
    ), (
      x: 0.317,
      y: 0.77
    ), regions: (
      head: (x: 0.34, y: 0.74),
      middle: (x: 0.329, y: 0.756),
      lower: (x: 0.26, y: 0.793)
    )),
    TruthActor('crab', (
      x0: 0.416,
      y0: 0.689,
      x1: 0.669,
      y1: 0.948
    ), (
      x: 0.53,
      y: 0.823
    ), regions: (
      head: (x: 0.513, y: 0.704),
      middle: (x: 0.582, y: 0.855),
      lower: (x: 0.465, y: 0.923)
    )),
    TruthActor('blue fish', (
      x0: 0.707,
      y0: 0.574,
      x1: 0.835,
      y1: 0.672
    ), (
      x: 0.761,
      y: 0.622
    ), regions: (
      head: (x: 0.769, y: 0.592),
      middle: (x: 0.782, y: 0.638),
      lower: (x: 0.771, y: 0.656)
    )),
    TruthActor('green fish', (
      x0: 0.846,
      y0: 0.722,
      x1: 0.974,
      y1: 0.814
    ), (
      x: 0.918,
      y: 0.767
    ), regions: (
      head: (x: 0.905, y: 0.74),
      middle: (x: 0.9, y: 0.786),
      lower: (x: 0.917, y: 0.801)
    )),
  ], [
    (name: 'water scribble in the big tank', seed: (x: 0.447, y: 0.414)),
    (name: 'sand scribble', seed: (x: 0.418, y: 0.928)),
    (name: 'big tank wall by the octopus', seed: (x: 0.021, y: 0.654)),
    (name: 'big tank wall by the crab', seed: (x: 0.641, y: 0.723)),
    (name: 'water scribble in the small tank', seed: (x: 0.841, y: 0.582)),
  ], [
    TruthItem('big tank', 'scenery',
        (x0: 0.007, y0: 0.305, x1: 0.661, y1: 0.978), (x: 0.334, y: 0.321)),
    TruthItem('small tank', 'scenery',
        (x0: 0.677, y0: 0.474, x1: 0.993, y1: 0.952), (x: 0.975, y: 0.696)),
    TruthItem('lamp over the tank', 'scenery',
        (x0: 0.26, y0: 0.009, x1: 0.391, y1: 0.325), (x: 0.326, y: 0.16)),
    TruthItem('sea plant', 'scenery',
        (x0: 0.428, y0: 0.554, x1: 0.52, y1: 0.962), (x: 0.478, y: 0.749)),
    TruthItem('rock', 'prop', (x0: 0.241, y0: 0.778, x1: 0.425, y1: 0.973),
        (x: 0.333, y: 0.875)),
    TruthItem('castle', 'prop', (x0: 0.786, y0: 0.786, x1: 0.894, y1: 0.944),
        (x: 0.839, y: 0.874)),
  ]),
  TruthPhoto('boy-in-the-kitchen', 0, true, [
    (x: 0.0, y: 0.0),
    (x: 1.0, y: 0.0),
    (x: 1.0, y: 1.0),
    (x: 0.0, y: 1.0)
  ], [
    TruthActor('boy', (
      x0: 0.381,
      y0: 0.439,
      x1: 0.75,
      y1: 0.888
    ), (
      x: 0.56,
      y: 0.636
    ), regions: (
      head: (x: 0.607, y: 0.494),
      middle: (x: 0.541, y: 0.691),
      lower: (x: 0.613, y: 0.868)
    )),
    TruthActor('cat', (
      x0: 0.723,
      y0: 0.717,
      x1: 0.929,
      y1: 0.875
    ), (
      x: 0.82,
      y: 0.811
    ), regions: (
      head: (x: 0.765, y: 0.748),
      middle: (x: 0.819, y: 0.841),
      lower: (x: 0.838, y: 0.86)
    )),
  ], [
    (name: 'floor scribble', seed: (x: 0.399, y: 0.893)),
    (name: 'table', seed: (x: 0.341, y: 0.722)),
  ], [
    TruthItem('ceiling lamp', 'scenery',
        (x0: 0.394, y0: 0.0, x1: 0.551, y1: 0.174), (x: 0.469, y: 0.058)),
    TruthItem('window', 'scenery', (x0: 0.072, y0: 0.133, x1: 0.331, y1: 0.319),
        (x: 0.202, y: 0.226)),
    TruthItem('clock', 'scenery', (x0: 0.478, y0: 0.141, x1: 0.631, y1: 0.268),
        (x: 0.558, y: 0.204)),
    TruthItem('shelf with cups', 'scenery',
        (x0: 0.685, y0: 0.118, x1: 0.98, y1: 0.296), (x: 0.833, y: 0.205)),
    TruthItem('fridge', 'scenery', (x0: 0.011, y0: 0.404, x1: 0.214, y1: 0.891),
        (x: 0.112, y: 0.67)),
    TruthItem('table', 'scenery', (x0: 0.21, y0: 0.695, x1: 0.474, y1: 0.885),
        (x: 0.437, y: 0.721)),
    TruthItem('cake with a candle', 'prop',
        (x0: 0.268, y0: 0.564, x1: 0.414, y1: 0.726), (x: 0.341, y: 0.687)),
    TruthItem('chair', 'scenery', (x0: 0.679, y0: 0.649, x1: 0.826, y1: 0.877),
        (x: 0.706, y: 0.772)),
    TruthItem('stove with a pot', 'scenery',
        (x0: 0.864, y0: 0.52, x1: 1.0, y1: 0.876), (x: 0.999, y: 0.743)),
    TruthItem('cat bowl', 'prop', (x0: 0.739, y0: 0.879, x1: 0.856, y1: 0.938),
        (x: 0.81, y: 0.908)),
  ]),
];
