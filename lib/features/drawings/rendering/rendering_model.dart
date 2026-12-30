// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `rendering` of `drawings`: the flat image rules of `rendering.dart`
/// without its renderers and providers, for the module's model entry `drawings_model.dart` (plan
/// module-model-entries). `scripts/check_boundaries.py` checks that it exports only `domain/`
/// files.
library;

export 'domain/flat_images.dart' show containedInFlat;
