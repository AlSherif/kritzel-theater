// SPDX-License-Identifier: AGPL-3.0-or-later

import '../data/bundled_voice_packs.dart';

/// Puts the own voices' credits and licence texts on Flutter's licence page (the settings hub's
/// "Licences"); called once from `main` before the first frame (ADR-0021, Decision 12).
void registerVoiceLicences() => BundledVoicePacks().registerLicences();
