// SPDX-License-Identifier: AGPL-3.0-or-later

import '../data/model/bundled_cut_out_model.dart';

/// Puts the cut-out model's credits, licence (Apache-2.0) and notice on Flutter's licence page
/// (the settings hub's "Licences") when the model is in the build; called once from `main`
/// before the first frame (plan cut-out-fix, ADR-0025).
void registerCutOutModelLicence() => BundledCutOutModel().registerLicence();
