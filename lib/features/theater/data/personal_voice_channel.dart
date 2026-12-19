// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/personal_voice.dart';
import '../domain/voice_choice.dart';
import 'voice_catalog.dart';

/// The Personal Voice of this device: [PersonalVoiceChannel] on iOS, [NoPersonalVoice]
/// everywhere else.
PersonalVoicePort devicePersonalVoice() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
        ? PersonalVoiceChannel()
        : const NoPersonalVoice();

/// [PersonalVoicePort] over the iOS runner's method channel `kritzel/theater/personal_voice`
/// (`ios/Runner/TheaterPersonalVoiceChannel.swift`: `status`, `request`, `voices`; native code
/// home rule, architecture §8).
///
/// A missing or failing channel counts as [PersonalVoiceAccess.unsupported] and no voices.
class PersonalVoiceChannel implements PersonalVoicePort {
  PersonalVoiceChannel([MethodChannel? channel])
      : _channel =
            channel ?? const MethodChannel('kritzel/theater/personal_voice');

  final MethodChannel _channel;

  @override
  Future<PersonalVoiceAccess> access() => _access('status');

  @override
  Future<PersonalVoiceAccess> requestAccess() => _access('request');

  @override
  Future<List<VoiceOption>> voices() async {
    final Object? raw;
    try {
      raw = await _channel.invokeMethod<Object?>('voices');
    } on Object {
      return const [];
    }
    if (raw is! List) return const [];
    return [
      for (final entry in raw)
        if (entry is Map)
          if (voiceFromPlatform(entry) case final voice?) voice.asPersonal()
    ];
  }

  Future<PersonalVoiceAccess> _access(String method) async {
    try {
      final name = await _channel.invokeMethod<String>(method);
      return PersonalVoiceAccess.values.firstWhere(
          (access) => access.name == name,
          orElse: () => PersonalVoiceAccess.unsupported);
    } on Object {
      return PersonalVoiceAccess.unsupported;
    }
  }
}
