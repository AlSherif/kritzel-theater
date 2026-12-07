// SPDX-License-Identifier: AGPL-3.0-or-later

/// ai_access: connects the parent's OpenRouter account and is the only way off the device for AI requests (consent, `data_collection: deny`, kid-safe prompt and output check, model per task).
///
/// Public entry point of the module: other modules import only this file.
/// Public API arrives with M3.
/// See docs/modules/ai_access.md.
library;
