// SPDX-License-Identifier: AGPL-3.0-or-later

/// The preferences of a family that uses its own OpenRouter account and has given its consent
/// (as before plan kritzel-ai-provider): the way `openrouter-own` and the consent in its legacy
/// entries. The device tests run the store build, whose default way without an own key is Kritzel
/// AI; a test whose AI goes to a fake gateway seeds these, with [more] of its own.
Map<String, Object> ownAiAccountPrefs([Map<String, Object> more = const {}]) =>
    {
      'ai_access.provider': 'openrouter-own',
      'ai_access.consent.version': 1,
      'ai_access.consent.givenAt': '2026-12-15T09:00:00.000Z',
      'ai_access.consent.provider': 'https://openrouter.ai/api/v1',
      ...more,
    };
