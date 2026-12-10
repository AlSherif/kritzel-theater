// SPDX-License-Identifier: AGPL-3.0-or-later

// The display rule's case table (ADR-0012), shared by the two implementations: drawings'
// `displayPose` (composer and review previews) and the theater's `spritePose` (the stage).

/// One case: a figure drawn as [view] with [heading] shown to look [wantedLeft] ? left : right.
typedef OrientationCase = ({
  String view,
  int? heading,
  bool wantedLeft,
  bool mirrored,
  int rotation,
});

const orientationCases = <OrientationCase>[
  // Side: mirrored iff the drawn look differs from the wanted look.
  (view: 'side', heading: 0, wantedLeft: false, mirrored: false, rotation: 0),
  (view: 'side', heading: 0, wantedLeft: true, mirrored: true, rotation: 0),
  (view: 'side', heading: 180, wantedLeft: false, mirrored: true, rotation: 0),
  (view: 'side', heading: 180, wantedLeft: true, mirrored: false, rotation: 0),
  // Top: rotated by (wanted angle − heading), never mirrored.
  (view: 'top', heading: 0, wantedLeft: false, mirrored: false, rotation: 0),
  (view: 'top', heading: 0, wantedLeft: true, mirrored: false, rotation: 180),
  (view: 'top', heading: 90, wantedLeft: false, mirrored: false, rotation: -90),
  (view: 'top', heading: 90, wantedLeft: true, mirrored: false, rotation: 90),
  (view: 'top', heading: 180, wantedLeft: true, mirrored: false, rotation: 0),
  (
    view: 'top',
    heading: 225,
    wantedLeft: false,
    mirrored: false,
    rotation: 135
  ),
  (view: 'top', heading: 270, wantedLeft: false, mirrored: false, rotation: 90),
  (
    view: 'top',
    heading: 315,
    wantedLeft: true,
    mirrored: false,
    rotation: -135
  ),
  // Front and none: mirrored iff the wanted look is left.
  (
    view: 'front',
    heading: null,
    wantedLeft: false,
    mirrored: false,
    rotation: 0
  ),
  (view: 'front', heading: null, wantedLeft: true, mirrored: true, rotation: 0),
  (
    view: 'none',
    heading: null,
    wantedLeft: false,
    mirrored: false,
    rotation: 0
  ),
  (view: 'none', heading: null, wantedLeft: true, mirrored: true, rotation: 0),
];
