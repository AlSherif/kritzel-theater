// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model of the part `lighting` (plan lighting-part): its domain values only, for the other
/// parts' domain code (the stage's `TheaterImages` delivers the light sources and the
/// setting words).
library;

export 'domain/stage_light_source.dart'
    show LayerLight, LightWords, PlateLight, StageLightReader, StageLightSource;
export 'domain/stage_setting_reader.dart' show StageSettingReader;
