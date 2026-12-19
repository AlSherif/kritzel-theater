// SPDX-License-Identifier: AGPL-3.0-or-later

import 'voice_choice.dart';

/// Whether the app may use the parent's Apple Personal Voice (iOS 17+).
enum PersonalVoiceAccess {
  /// No Personal Voice on this platform (Android, iOS before 17, a device that can't have one).
  unsupported,

  /// Not asked yet: the family can ask iOS once.
  notDetermined,

  /// Not allowed (asked before, or apps may not ask): only the iOS Settings can change it.
  denied,

  /// Allowed: the device's Personal Voices can be listed and speak.
  authorized,
}

/// The device's Personal Voices: a voice the parent created on their own device, which stays
/// there. The app never ships or sends one; using it is local speech synthesis (ADR-0009).
abstract interface class PersonalVoicePort {
  /// The current access; never asks.
  Future<PersonalVoiceAccess> access();

  /// Asks the system once (its own prompt) and answers the resulting access.
  Future<PersonalVoiceAccess> requestAccess();

  /// The device's Personal Voices ([VoiceOption.personal]); empty unless access is authorized.
  Future<List<VoiceOption>> voices();
}

/// No Personal Voice: Android, tests and any platform without one.
final class NoPersonalVoice implements PersonalVoicePort {
  const NoPersonalVoice();

  @override
  Future<PersonalVoiceAccess> access() async => PersonalVoiceAccess.unsupported;

  @override
  Future<PersonalVoiceAccess> requestAccess() async =>
      PersonalVoiceAccess.unsupported;

  @override
  Future<List<VoiceOption>> voices() async => const [];
}
