// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `settings` of the module `themes` (ADR-0031, plan look-setting): choosing the look.
/// The first-start question "Who is the app for?" ([LookFirstStart]) and the settings section
/// "Look" ([LookSettingsSection]: the four looks, a preview, the grown-ups' pencil choices,
/// "Less motion" and "Sounds"). Uses `components` and `definitions`; knows no story audience
/// (the app shell sets the matching one after the first start and offers it after a change in
/// the settings, `lib/app/look_offer.dart`).
library;

export 'presentation/look_first_start.dart' show LookFirstStart;
export 'presentation/look_settings_section.dart' show LookSettingsSection;
