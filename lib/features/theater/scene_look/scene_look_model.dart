// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model of the part `scene_look`: its domain values only, for `lighting` and the other
/// parts' domain code (the stage's `TheaterImages` delivers the drawn clouds).
library;

export 'domain/stage_cloud.dart'
    show
        CloudHold,
        CloudWeather,
        LayerCloud,
        PlateCloud,
        StageCloud,
        StageCloudReader,
        cloudHoldOfStep,
        cloudShade,
        downpourDark,
        galeStrength,
        noCloudHold,
        windDrift,
        wrappedCentre;
