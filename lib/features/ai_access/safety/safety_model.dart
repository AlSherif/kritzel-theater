// SPDX-License-Identifier: AGPL-3.0-or-later

/// The model entry of the part `safety` of `ai_access`: the audiences, their rules and the word
/// check of `safety.dart`, without the providers, for the domain code of the other parts (plan
/// module-model-entries). Its whole compile closure is pure Dart; `scripts/check_boundaries.py`
/// checks that it exports only `domain/` files.
library;

export 'domain/audience_rules.dart'
    show AiAudience, AudienceRules, AudienceSetting, FixedAudience;
export 'domain/word_check.dart' show WordCheck, WordLists;
export 'domain/word_ports.dart' show FineWords, WordListSource;
