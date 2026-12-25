// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/kritzel_ai_ports.dart';

/// The device's attestation through the app's own channels (native code home rule, architecture
/// §8): App Attest on iOS (`kritzel/ai_access/app_attest`, `ios/Runner/AiAccessAppAttestChannel.swift`)
/// and Play Integrity in the Play build (`kritzel/ai_access/play_integrity`,
/// `android/app/src/play/.../AiAccessPlayIntegrityChannel.kt`; the F-Droid build has neither
/// the channel nor this file). Anything that fails gives [NoAttestation]: the starter is then
/// refused, an invite code still works.
final class PlatformAttestation implements InstallAttestation {
  PlatformAttestation(
      {TargetPlatform? platform,
      Future<int?> Function()? cloudProjectNumber,
      MethodChannel? appAttest,
      MethodChannel? playIntegrity})
      : _platform = platform ?? defaultTargetPlatform,
        _cloudProjectNumber = cloudProjectNumber ?? _none,
        _appAttest = appAttest ?? const MethodChannel(appAttestChannel),
        _playIntegrity =
            playIntegrity ?? const MethodChannel(playIntegrityChannel);

  static const appAttestChannel = 'kritzel/ai_access/app_attest';
  static const playIntegrityChannel = 'kritzel/ai_access/play_integrity';

  final TargetPlatform _platform;
  final MethodChannel _appAttest;
  final MethodChannel _playIntegrity;

  /// The Play app's Google Cloud project number, when configured (`kritzel_ai.json`).
  final Future<int?> Function() _cloudProjectNumber;

  static Future<int?> _none() async => null;

  @override
  String get platform => _platform == TargetPlatform.iOS ? 'ios' : 'android';

  @override
  Future<AttestationProof> attest(String challenge) async {
    try {
      return switch (_platform) {
        TargetPlatform.iOS => await _attestApple(challenge),
        TargetPlatform.android => await _attestGoogle(challenge),
        _ => const NoAttestation(),
      };
    } on Object {
      return const NoAttestation();
    }
  }

  Future<AttestationProof> _attestApple(String challenge) async {
    if (await _appAttest.invokeMethod<bool>('isSupported') != true) {
      return const NoAttestation();
    }
    final keyId = await _appAttest.invokeMethod<String>('generateKey');
    if (keyId == null || keyId.isEmpty) return const NoAttestation();
    // The service checks the attestation against the SHA-256 of the challenge's UTF-8 bytes.
    final hash = sha256.convert(utf8.encode(challenge)).bytes;
    final attestation = await _appAttest.invokeMethod<String>('attestKey',
        {'keyId': keyId, 'clientDataHash': Uint8List.fromList(hash)});
    if (attestation == null || attestation.isEmpty) {
      return const NoAttestation();
    }
    return AppAttestProof(
        keyId: keyId, attestationObject: attestation, challenge: challenge);
  }

  Future<AttestationProof> _attestGoogle(String challenge) async {
    // The challenge is the token's nonce (URL-safe base64, as the service makes it).
    final project = await _cloudProjectNumber();
    final token = await _playIntegrity.invokeMethod<String>('requestToken', {
      'nonce': challenge,
      if (project != null) 'cloudProjectNumber': project,
    });
    if (token == null || token.isEmpty) return const NoAttestation();
    return PlayIntegrityProof(token);
  }
}
