// SPDX-License-Identifier: AGPL-3.0-or-later

import '../data/bundled_image_check_model.dart';

/// Puts the image check model's credits, licence (Apache-2.0) and the export's notices on
/// Flutter's licence page (the settings hub's "Licences") when the model is in the build;
/// called once from `main` before the first frame (plan image-check).
void registerImageCheckModelLicence() =>
    BundledImageCheckModel().registerLicence();
