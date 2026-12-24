// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `safety` of `ai_access` (the bottom part; plans audience-setting and language-check): who
/// the AI writes for ([AiAudience]), the fixed rules per audience with the parent's extra rules
/// after them ([AudienceRules], the preambles) and the port the gateway reads them through
/// ([AudienceSetting]); the word check for improper language ([WordCheck]) with its lists
/// ([WordListSource]) and the parent's fine words ([FineWords]), and their providers. The other
/// parts use it only through this entry; see docs/modules/ai_access.md, "Structure (level 2)".
library;

export 'domain/audience_rules.dart';
export 'domain/preambles.dart';
export 'domain/word_check.dart';
export 'domain/word_ports.dart';
export 'presentation/safety_providers.dart'
    show fineWordListProvider, fineWordsProvider, wordListSourceProvider;
