// SPDX-License-Identifier: AGPL-3.0-or-later

/// `scene_look`, a part of `theater` (ADR-0023; review of the lighting code S1): how a scene
/// looks. The scene look layer ([SceneLookLayer]) resolves a scene's look, writes the stage's
/// light rig (ADR-0036) and plays the scene's weather and mood; the drawn clouds
/// ([DrawnClouds]) react to that weather. It reads the light model from `effects`, the look
/// definitions from `looks` and the weather renderers from `weather`; `stage` builds and calls
/// it, `lighting` reads only its cloud values.
///
/// The entry the other parts of `theater` use; `scripts/check_boundaries.py` enforces it. See
/// docs/modules/theater.md, "Structure (level 2)".
library;

export 'domain/stage_cloud.dart'
    show
        CloudHold,
        CloudWeather,
        LayerCloud,
        PlateCloud,
        StageCloud,
        StageCloudReader,
        cloudShade;
export 'presentation/drawn_clouds.dart' show DrawnClouds;
export 'presentation/scene_look_layer.dart' show SceneLookLayer;
