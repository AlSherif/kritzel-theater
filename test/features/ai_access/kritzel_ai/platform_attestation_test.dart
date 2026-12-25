// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/data/platform_attestation.dart';
import 'package:kritzel_theater/features/ai_access/kritzel_ai/domain/kritzel_ai_ports.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;

  void answer(String channel, Object? Function(MethodCall call) handler) =>
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
        calls.add(call);
        return handler(call);
      });

  setUp(() => calls = []);
  tearDown(() {
    messenger.setMockMethodCallHandler(
        const MethodChannel(PlatformAttestation.appAttestChannel), null);
    messenger.setMockMethodCallHandler(
        const MethodChannel(PlatformAttestation.playIntegrityChannel), null);
  });

  group('App Attest (iOS)', () {
    final attestation = PlatformAttestation(platform: TargetPlatform.iOS);

    test('the clientDataHash is the SHA-256 of the challenge\'s UTF-8 bytes',
        () async {
      answer(
          PlatformAttestation.appAttestChannel,
          (call) => switch (call.method) {
                'isSupported' => true,
                'generateKey' => 'key-1',
                'attestKey' => 'b2JqZWN0',
                _ => null,
              });
      final proof = await attestation.attest('chällenge');
      expect(attestation.platform, 'ios');
      expect(proof, isA<AppAttestProof>());
      proof as AppAttestProof;
      expect(proof.keyId, 'key-1');
      expect(proof.attestationObject, 'b2JqZWN0');
      expect(proof.challenge, 'chällenge');
      final attest = calls.last;
      expect(attest.method, 'attestKey');
      expect((attest.arguments as Map)['keyId'], 'key-1');
      expect((attest.arguments as Map)['clientDataHash'],
          sha256.convert(utf8.encode('chällenge')).bytes);
    });

    test('unsupported (a simulator) or failing gives no attestation', () async {
      answer(PlatformAttestation.appAttestChannel, (call) => false);
      expect(await attestation.attest('c'), isA<NoAttestation>());
      expect(calls.map((c) => c.method), ['isSupported']);
      answer(
          PlatformAttestation.appAttestChannel,
          (call) => call.method == 'isSupported'
              ? true
              : throw PlatformException(code: 'appAttest'));
      expect(await attestation.attest('c'), isA<NoAttestation>());
    });
  });

  group('Play Integrity (Android)', () {
    test('the challenge is the nonce; the cloud project number when configured',
        () async {
      answer(PlatformAttestation.playIntegrityChannel, (call) => 'token-1');
      final proof = await PlatformAttestation(
          platform: TargetPlatform.android,
          cloudProjectNumber: () async => 1234).attest('nonce-1');
      expect((proof as PlayIntegrityProof).token, 'token-1');
      expect(calls.single.method, 'requestToken');
      expect(calls.single.arguments,
          {'nonce': 'nonce-1', 'cloudProjectNumber': 1234});
    });

    test('no channel (no Play services) gives no attestation', () async {
      final proof = await PlatformAttestation(platform: TargetPlatform.android)
          .attest('nonce');
      expect(proof, isA<NoAttestation>());
    });
  });
}
