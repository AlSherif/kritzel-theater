// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `safety` of `ai_access` (the bottom part, pure domain; plan audience-setting): who the
/// AI writes for ([AiAudience]), the fixed rules per audience with the parent's extra rules after
/// them ([AudienceRules], the preambles) and the port the gateway reads them through
/// ([AudienceSetting]). The batch's plan language-check adds the word check here. The other parts
/// use it only through this entry; see docs/modules/ai_access.md, "Structure (level 2)".
library;

export 'domain/audience_rules.dart';
export 'domain/preambles.dart';
