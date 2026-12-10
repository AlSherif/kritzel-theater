// SPDX-License-Identifier: AGPL-3.0-or-later
// GENERATED from test/fixtures/drawings/real/expected.json (integration tests run on the device and
// can't read the repository); test/features/drawings/real_truth_copy_test.dart checks it matches.

import '../../test/support/real_photos.dart';

/// The ground truth of the real photos (expected.json) as Dart.
final List<TruthPhoto> realTruth = [
  TruthPhoto(
    'family-on-meadow-sideways',
    1,
    true,
    [(x: 0.0, y: 0.0), (x: 1.0, y: 0.0), (x: 1.0, y: 1.0), (x: 0.0, y: 1.0)],
    [
      TruthActor('tallest person', (x0: 0.06, y0: 0.16, x1: 0.21, y1: 0.59),
          (x: 0.12, y: 0.38)),
      TruthActor('person in blue', (x0: 0.23, y0: 0.15, x1: 0.38, y1: 0.53),
          (x: 0.28, y: 0.35)),
      TruthActor('middle person', (x0: 0.4, y0: 0.15, x1: 0.545, y1: 0.51),
          (x: 0.47, y: 0.37)),
      TruthActor('second smallest', (x0: 0.56, y0: 0.24, x1: 0.655, y1: 0.49),
          (x: 0.61, y: 0.4)),
      TruthActor('smallest', (x0: 0.66, y0: 0.28, x1: 0.755, y1: 0.505),
          (x: 0.7, y: 0.42)),
    ],
    [
      (name: 'rainbow', seed: (x: 0.378, y: 0.077)),
      (name: 'sky scribble right', seed: (x: 0.547, y: 0.105)),
      (name: 'hill line right', seed: (x: 0.782, y: 0.505)),
      (name: 'sky scribble left', seed: (x: 0.049, y: 0.105)),
      (name: 'hill line left', seed: (x: 0.124, y: 0.61)),
    ],
  ),
  TruthPhoto(
    'cat-by-tree-sideways',
    1,
    true,
    [(x: 0.0, y: 0.0), (x: 1.0, y: 0.0), (x: 1.0, y: 1.0), (x: 0.0, y: 1.0)],
    [
      TruthActor('cat', (x0: 0.59, y0: 0.225, x1: 0.815, y1: 0.62),
          (x: 0.68, y: 0.38)),
    ],
    [
      (name: 'ground scribble', seed: (x: 0.547, y: 0.645)),
    ],
  ),
  TruthPhoto(
    'painted-owl-on-branch',
    0,
    false,
    [
      (x: 0.01, y: 0.01),
      (x: 1.0, y: 0.01),
      (x: 0.962, y: 0.99),
      (x: 0.01, y: 1.0)
    ],
    [
      TruthActor(
          'owl', (x0: 0.03, y0: 0.05, x1: 0.955, y1: 0.92), (x: 0.45, y: 0.6)),
    ],
    [],
  ),
  TruthPhoto(
    'pencil-princesses-sideways',
    1,
    false,
    [
      (x: 0.0, y: 0.0),
      (x: 1.0, y: 0.049),
      (x: 0.96, y: 0.97),
      (x: 0.0, y: 1.0)
    ],
    [
      TruthActor('princess left', (x0: 0.03, y0: 0.5, x1: 0.19, y1: 0.97),
          (x: 0.08, y: 0.62)),
      TruthActor('princess with star',
          (x0: 0.155, y0: 0.44, x1: 0.37, y1: 0.97), (x: 0.28, y: 0.66)),
      TruthActor('child', (x0: 0.38, y0: 0.69, x1: 0.46, y1: 0.96),
          (x: 0.43, y: 0.77)),
      TruthActor('large princess', (x0: 0.455, y0: 0.25, x1: 0.745, y1: 1.0),
          (x: 0.6, y: 0.42)),
      TruthActor('princess with glasses',
          (x0: 0.7, y0: 0.16, x1: 1.0, y1: 0.97), (x: 0.8, y: 0.33)),
    ],
    [],
  ),
  TruthPhoto(
    'animals-in-enclosures',
    0,
    false,
    [
      (x: 0.0, y: 0.0),
      (x: 1.0, y: 0.052),
      (x: 1.0, y: 0.985),
      (x: 0.0, y: 1.0)
    ],
    [
      TruthActor('bunny', (x0: 0.205, y0: 0.245, x1: 0.3, y1: 0.355),
          (x: 0.25, y: 0.31)),
      TruthActor('frog', (x0: 0.34, y0: 0.255, x1: 0.435, y1: 0.44),
          (x: 0.385, y: 0.31)),
      TruthActor('owl', (x0: 0.495, y0: 0.235, x1: 0.625, y1: 0.45),
          (x: 0.535, y: 0.3)),
      TruthActor('red bird left', (x0: 0.74, y0: 0.46, x1: 0.8, y1: 0.59),
          (x: 0.77, y: 0.52)),
      TruthActor('red bird right', (x0: 0.865, y0: 0.47, x1: 0.91, y1: 0.6),
          (x: 0.887, y: 0.53)),
    ],
    [
      (name: 'big fence', seed: (x: 0.4, y: 0.495)),
      (name: 'box', seed: (x: 0.25, y: 0.39)),
      (name: 'enclosure ground', seed: (x: 0.4, y: 0.44)),
      (name: 'house', seed: (x: 0.84, y: 0.53)),
      (name: 'small fence', seed: (x: 0.84, y: 0.618)),
    ],
  ),
  TruthPhoto(
    'girl-in-her-room',
    0,
    true,
    [(x: 0.0, y: 0.0), (x: 1.0, y: 0.0), (x: 1.0, y: 1.0), (x: 0.0, y: 1.0)],
    [
      TruthActor('girl', (x0: 0.45, y0: 0.375, x1: 0.61, y1: 0.635),
          (x: 0.52, y: 0.55)),
    ],
    [
      (name: 'TV', seed: (x: 0.377, y: 0.467)),
      (name: 'toy', seed: (x: 0.458, y: 0.547)),
    ],
  ),
];
