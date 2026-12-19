// SPDX-License-Identifier: AGPL-3.0-or-later

import '../domain/voice_packs.dart';

/// Puts the own voices' credits and licence texts on Flutter's licence page (the settings hub's
/// "Licences"); called once from `main` before the first frame with the app's [packs]
/// (`voicePacksProvider`; ADR-0021, Decision 12).
void registerVoiceLicences(VoicePacks packs) => packs.registerLicences();
