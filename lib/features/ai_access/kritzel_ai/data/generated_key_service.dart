// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/install_id.dart';
import '../domain/kritzel_ai_ports.dart';
import 'key_service_api/api.dart' as api;

/// The [KeyService] on the client generated from the key service's spec
/// (`scripts/generate_key_service_client.sh`, CLAUDE.md "API contracts"). It sends only what the
/// spec names (the install id, the platform, the attestation, an invite code; the install secret
/// as a bearer token) and logs nothing. A failure becomes a [KeyServiceFailure] with the status and
/// the error code; no connection is status 0. Answers are read with the generated models; one they
/// can't read (a value this app doesn't know yet, e.g. a newer allowance kind) is read field by
/// field instead of failing (ADR-0026).
final class GeneratedKeyService implements KeyService {
  GeneratedKeyService(this.serviceUrl, {http.Client? client})
      : _client = client ?? http.Client();

  /// The service's base URL (`assets/ai_access/kritzel_ai.json`).
  final Uri serviceUrl;
  final http.Client _client;

  api.DefaultApi _api({String? secret}) {
    final auth = api.HttpBearerAuth();
    if (secret != null) auth.accessToken = secret;
    final base = serviceUrl.toString();
    return api.DefaultApi(api.ApiClient(
        basePath:
            base.endsWith('/') ? base.substring(0, base.length - 1) : base,
        authentication: auth)
      ..client = _client);
  }

  /// Lets go of the HTTP client.
  void close() => _client.close();

  @override
  Future<String> challenge() async {
    final body = await _send(() => _api().getChallengeWithHttpInfo());
    final read = _tryRead(() => api.ChallengeResponse.fromJson(body));
    final challenge = read?.challenge ?? _map(body)['challenge'];
    if (challenge is! String || challenge.isEmpty) {
      throw const KeyServiceFailure(502, 'invalid_answer');
    }
    return challenge;
  }

  @override
  Future<Registration> register({
    required InstallId installId,
    required String platform,
    required AttestationProof attestation,
    String? inviteCode,
    String? installSecret,
  }) async {
    final request = _WireRegisterRequest(
      installId: installId.value,
      platform: platform == 'ios'
          ? api.RegisterRequestPlatformEnum.ios
          : api.RegisterRequestPlatformEnum.android,
      attestation: _WireAttestation(_attestationJson(attestation)),
      inviteCode: inviteCode,
    );
    final body = await _send(
        () => _api(secret: installSecret).registerInstallWithHttpInfo(request));
    final read = _tryRead(() => api.RegisterResponse.fromJson(body));
    if (read != null) {
      return Registration(
          key: read.openRouterKey,
          installSecret: read.installSecret,
          allowance: _fromModel(read.allowance));
    }
    final map = _map(body);
    final key = map['openRouterKey'], secret = map['installSecret'];
    if (key is! String || secret is! String || key.isEmpty || secret.isEmpty) {
      throw const KeyServiceFailure(502, 'invalid_answer');
    }
    return Registration(
        key: key,
        installSecret: secret,
        allowance: _allowance(map['allowance']));
  }

  @override
  Future<Allowance> redeemInvite(
      {required InstallId installId,
      required String installSecret,
      required String inviteCode}) async {
    final body = await _send(() => _api(secret: installSecret)
        .redeemInviteWithHttpInfo(
            installId.value, api.InviteRequest(inviteCode: inviteCode)));
    final read = _tryRead(() => api.InviteResponse.fromJson(body));
    return read != null
        ? _fromModel(read.allowance)
        : _allowance(_map(body)['allowance']);
  }

  @override
  Future<void> deleteKey(
      {required InstallId installId, required String installSecret}) async {
    await _send(() =>
        _api(secret: installSecret).deleteKeyWithHttpInfo(installId.value));
  }

  @override
  Future<Allowance> confirmPurchase(
      {required InstallId installId,
      required String installSecret,
      required PurchaseStore store,
      required String verification}) async {
    final request = _WirePurchaseRequest(
      installId: installId.value,
      store: store == PurchaseStore.appStore
          ? api.PurchaseRequestStoreEnum.appStore
          : api.PurchaseRequestStoreEnum.googlePlay,
      signedTransaction: store == PurchaseStore.appStore ? verification : null,
      purchaseToken: store == PurchaseStore.googlePlay ? verification : null,
    );
    final body = await _send(
        () => _api(secret: installSecret).confirmPurchaseWithHttpInfo(request));
    final read = _tryRead(() => api.PurchaseResponse.fromJson(body));
    return read != null
        ? _fromModel(read.allowance)
        : _allowance(_map(body)['allowance']);
  }

  /// The answer's decoded JSON body, or a [KeyServiceFailure].
  Future<Object?> _send(Future<http.Response> Function() call) async {
    final http.Response response;
    try {
      response = await call();
    } on api.ApiException catch (error) {
      // The generated client wraps a failed connection (socket, TLS, I/O, HTTP client) this way.
      throw KeyServiceFailure(error.innerException != null ? 0 : error.code);
    } on Object {
      throw const KeyServiceFailure(0);
    }
    Object? body;
    try {
      body = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException {
      body = null;
    }
    if (response.statusCode >= 400) {
      final code = body is Map ? body['error'] : null;
      throw KeyServiceFailure(
          response.statusCode, code is String ? code : null);
    }
    return body;
  }

  static T? _tryRead<T>(T? Function() read) {
    try {
      return read();
    } on Object {
      return null;
    }
  }

  static Map<String, Object?> _map(Object? body) =>
      body is Map ? body.cast<String, Object?>() : const {};

  // A subscription's allowance renews with each store period: shown as monthly.
  static Allowance _fromModel(api.Allowance model) => Allowance(
      kind: model.kind.toJson(),
      limitUsd: model.limitUsd.toDouble(),
      monthly: model.resets == api.AllowanceResetsEnum.monthly ||
          model.resets == api.AllowanceResetsEnum.period,
      periodEnd: model.periodEnd);

  static Allowance _allowance(Object? json) {
    final map = _map(json);
    final kind = map['kind'], limit = map['limitUsd'], resets = map['resets'];
    final periodEnd = map['periodEnd'];
    if (kind is! String || limit is! num) {
      throw const KeyServiceFailure(502, 'invalid_answer');
    }
    return Allowance(
        kind: kind,
        limitUsd: limit.toDouble(),
        monthly: resets == 'monthly' || resets == 'period',
        periodEnd: periodEnd is String ? periodEnd : null);
  }

  static Map<String, Object?> _attestationJson(AttestationProof proof) =>
      switch (proof) {
        AppAttestProof(
          :final keyId,
          :final attestationObject,
          :final challenge
        ) =>
          api.AppAttestAttestation(
                  kind: api.AppAttestAttestationKindEnum.appAttest,
                  keyId: keyId,
                  attestationObject: attestationObject,
                  challenge: challenge)
              .toJson(),
        PlayIntegrityProof(:final token) => api.PlayIntegrityAttestation(
                kind: api.PlayIntegrityAttestationKindEnum.playIntegrity,
                token: token)
            .toJson(),
        NoAttestation() =>
          api.NoAttestation(kind: api.NoAttestationKindEnum.none).toJson(),
      };
}

/// The generator writes an absent optional field as `null`, which the service's schema refuses
/// (`inviteCode` is optional, not nullable): this leaves it out.
final class _WireRegisterRequest extends api.RegisterRequest {
  _WireRegisterRequest({
    required super.installId,
    required super.platform,
    required super.attestation,
    super.inviteCode,
  });

  @override
  Map<String, dynamic> toJson() =>
      super.toJson()..removeWhere((_, value) => value == null);
}

/// Leaves out the store field that doesn't apply (the generator writes `null`, which the service's
/// schema refuses for an optional field).
final class _WirePurchaseRequest extends api.PurchaseRequest {
  _WirePurchaseRequest({
    required super.installId,
    required super.store,
    super.signedTransaction,
    super.purchaseToken,
  });

  @override
  Map<String, dynamic> toJson() =>
      super.toJson()..removeWhere((_, value) => value == null);
}

/// The generator merges the spec's `oneOf` attestation into one class with every variant's
/// fields; this sends only the chosen variant's own generated model.
final class _WireAttestation extends api.Attestation {
  _WireAttestation(this._json)
      : super(
            kind: api.AttestationKindEnum.none,
            keyId: '',
            attestationObject: '',
            challenge: '',
            token: '');

  final Map<String, Object?> _json;

  @override
  Map<String, dynamic> toJson() => _json;
}

/// A [KeyService] whose service URL is read on first use (the config is an asset), then the
/// [GeneratedKeyService] for it.
final class LazyKeyService implements KeyService {
  LazyKeyService(this._make);

  final Future<KeyService> Function() _make;
  Future<KeyService>? _service;

  Future<KeyService> get _current => _service ??= _make();

  @override
  Future<String> challenge() async => (await _current).challenge();

  @override
  Future<Registration> register({
    required InstallId installId,
    required String platform,
    required AttestationProof attestation,
    String? inviteCode,
    String? installSecret,
  }) async =>
      (await _current).register(
          installId: installId,
          platform: platform,
          attestation: attestation,
          inviteCode: inviteCode,
          installSecret: installSecret);

  @override
  Future<Allowance> redeemInvite(
          {required InstallId installId,
          required String installSecret,
          required String inviteCode}) async =>
      (await _current).redeemInvite(
          installId: installId,
          installSecret: installSecret,
          inviteCode: inviteCode);

  @override
  Future<void> deleteKey(
          {required InstallId installId,
          required String installSecret}) async =>
      (await _current)
          .deleteKey(installId: installId, installSecret: installSecret);

  @override
  Future<Allowance> confirmPurchase(
          {required InstallId installId,
          required String installSecret,
          required PurchaseStore store,
          required String verification}) async =>
      (await _current).confirmPurchase(
          installId: installId,
          installSecret: installSecret,
          store: store,
          verification: verification);
}
