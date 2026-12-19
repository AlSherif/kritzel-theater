// SPDX-License-Identifier: AGPL-3.0-or-later

/// The voice language a story with [language] (its BCP 47 tag, e.g. "de") is spoken in (plan
/// story-store, Decision 7): a stored story always plays in its own language, whatever the
/// app's language is. "de" is German as spoken in Germany ("de-DE"), "en" American English
/// ("en-US"); a tag with a region, and any other language, as given.
String storyVoiceLanguage(String language) => switch (language.trim()) {
      'de' => 'de-DE',
      'en' => 'en-US',
      final other => other,
    };
