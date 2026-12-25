// SPDX-License-Identifier: AGPL-3.0-or-later
//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of key_service_api;

class DefaultApi {
  DefaultApi([ApiClient? apiClient])
      : apiClient = apiClient ?? defaultApiClient;

  final ApiClient apiClient;

  /// App Store Server Notifications V2
  ///
  /// Apple's renewal, refund, revoke and expiry notices; the signed payload is verified like a transaction.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [AppleNotificationRequest] appleNotificationRequest (required):
  Future<Response> appleNotificationWithHttpInfo(
    AppleNotificationRequest appleNotificationRequest, {
    Future<void>? abortTrigger,
  }) async {
    // ignore: prefer_const_declarations
    final path = r'/v1/notifications/apple';

    // ignore: prefer_final_locals
    Object? postBody = appleNotificationRequest;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    const contentTypes = <String>['application/json'];

    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// App Store Server Notifications V2
  ///
  /// Apple's renewal, refund, revoke and expiry notices; the signed payload is verified like a transaction.
  ///
  /// Parameters:
  ///
  /// * [AppleNotificationRequest] appleNotificationRequest (required):
  Future<NotificationResponse?> appleNotification(
    AppleNotificationRequest appleNotificationRequest, {
    Future<void>? abortTrigger,
  }) async {
    final response = await appleNotificationWithHttpInfo(
      appleNotificationRequest,
      abortTrigger: abortTrigger,
    );
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty &&
        response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(
        await _decodeBodyBytes(response),
        'NotificationResponse',
      ) as NotificationResponse;
    }
    return null;
  }

  /// Confirm a store subscription purchase or restore for an install
  ///
  /// The service verifies the purchase with the store (Apple's signed transaction, Google's subscription state) and raises the install's key to its usage plus the period's allowance, once per period (idempotent); a restore on another install moves what is left of the period there. The app finishes (iOS) or acknowledges (Google Play) the purchase only after a 200. Answers 404 while purchases are off.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PurchaseRequest] purchaseRequest (required):
  Future<Response> confirmPurchaseWithHttpInfo(
    PurchaseRequest purchaseRequest, {
    Future<void>? abortTrigger,
  }) async {
    // ignore: prefer_const_declarations
    final path = r'/v1/purchases';

    // ignore: prefer_final_locals
    Object? postBody = purchaseRequest;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    const contentTypes = <String>['application/json'];

    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Confirm a store subscription purchase or restore for an install
  ///
  /// The service verifies the purchase with the store (Apple's signed transaction, Google's subscription state) and raises the install's key to its usage plus the period's allowance, once per period (idempotent); a restore on another install moves what is left of the period there. The app finishes (iOS) or acknowledges (Google Play) the purchase only after a 200. Answers 404 while purchases are off.
  ///
  /// Parameters:
  ///
  /// * [PurchaseRequest] purchaseRequest (required):
  Future<PurchaseResponse?> confirmPurchase(
    PurchaseRequest purchaseRequest, {
    Future<void>? abortTrigger,
  }) async {
    final response = await confirmPurchaseWithHttpInfo(
      purchaseRequest,
      abortTrigger: abortTrigger,
    );
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty &&
        response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(
        await _decodeBodyBytes(response),
        'PurchaseResponse',
      ) as PurchaseResponse;
    }
    return null;
  }

  /// Delete an install's key, keeping what is left of its allowance
  ///
  /// The app's \"Disconnect Kritzel AI\". The key is deleted at OpenRouter; what was left of the allowance is kept for the current period (a subscription's period, the month of a monthly invite; a one-off amount until spent), so a later registration with the install secret gets a key limited to it. A key-less install answers 200 as well. It doesn't cancel a store subscription (only the store can).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] installId (required):
  Future<Response> deleteKeyWithHttpInfo(
    String installId, {
    Future<void>? abortTrigger,
  }) async {
    // ignore: prefer_const_declarations
    final path =
        r'/v1/installs/{installId}/key'.replaceAll('{installId}', installId);

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    const contentTypes = <String>[];

    return apiClient.invokeAPI(
      path,
      'DELETE',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Delete an install's key, keeping what is left of its allowance
  ///
  /// The app's \"Disconnect Kritzel AI\". The key is deleted at OpenRouter; what was left of the allowance is kept for the current period (a subscription's period, the month of a monthly invite; a one-off amount until spent), so a later registration with the install secret gets a key limited to it. A key-less install answers 200 as well. It doesn't cancel a store subscription (only the store can).
  ///
  /// Parameters:
  ///
  /// * [String] installId (required):
  Future<DeleteKeyResponse?> deleteKey(
    String installId, {
    Future<void>? abortTrigger,
  }) async {
    final response = await deleteKeyWithHttpInfo(
      installId,
      abortTrigger: abortTrigger,
    );
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty &&
        response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(
        await _decodeBodyBytes(response),
        'DeleteKeyResponse',
      ) as DeleteKeyResponse;
    }
    return null;
  }

  /// A one-time challenge for App Attest or Play Integrity (valid 5 minutes)
  ///
  /// Note: This method returns the HTTP [Response].
  Future<Response> getChallengeWithHttpInfo({
    Future<void>? abortTrigger,
  }) async {
    // ignore: prefer_const_declarations
    final path = r'/v1/challenge';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    const contentTypes = <String>[];

    return apiClient.invokeAPI(
      path,
      'GET',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// A one-time challenge for App Attest or Play Integrity (valid 5 minutes)
  Future<ChallengeResponse?> getChallenge({
    Future<void>? abortTrigger,
  }) async {
    final response = await getChallengeWithHttpInfo(
      abortTrigger: abortTrigger,
    );
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty &&
        response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(
        await _decodeBodyBytes(response),
        'ChallengeResponse',
      ) as ChallengeResponse;
    }
    return null;
  }

  /// Liveness
  ///
  /// Note: This method returns the HTTP [Response].
  Future<Response> getHealthWithHttpInfo({
    Future<void>? abortTrigger,
  }) async {
    // ignore: prefer_const_declarations
    final path = r'/v1/health';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    const contentTypes = <String>[];

    return apiClient.invokeAPI(
      path,
      'GET',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Liveness
  Future<HealthResponse?> getHealth({
    Future<void>? abortTrigger,
  }) async {
    final response = await getHealthWithHttpInfo(
      abortTrigger: abortTrigger,
    );
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty &&
        response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(
        await _decodeBodyBytes(response),
        'HealthResponse',
      ) as HealthResponse;
    }
    return null;
  }

  /// Google Play's real-time developer notifications (Pub/Sub push)
  ///
  /// Authenticated by the push's OIDC token (audience PUBSUB_AUDIENCE). The message names the purchase token; the subscription state is read from the Play Developer API.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PubSubPush] pubSubPush (required):
  Future<Response> googleNotificationWithHttpInfo(
    PubSubPush pubSubPush, {
    Future<void>? abortTrigger,
  }) async {
    // ignore: prefer_const_declarations
    final path = r'/v1/notifications/google';

    // ignore: prefer_final_locals
    Object? postBody = pubSubPush;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    const contentTypes = <String>['application/json'];

    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Google Play's real-time developer notifications (Pub/Sub push)
  ///
  /// Authenticated by the push's OIDC token (audience PUBSUB_AUDIENCE). The message names the purchase token; the subscription state is read from the Play Developer API.
  ///
  /// Parameters:
  ///
  /// * [PubSubPush] pubSubPush (required):
  Future<NotificationResponse?> googleNotification(
    PubSubPush pubSubPush, {
    Future<void>? abortTrigger,
  }) async {
    final response = await googleNotificationWithHttpInfo(
      pubSubPush,
      abortTrigger: abortTrigger,
    );
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty &&
        response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(
        await _decodeBodyBytes(response),
        'NotificationResponse',
      ) as NotificationResponse;
    }
    return null;
  }

  /// Redeem an invite code for a registered install
  ///
  /// Only a code that makes the allowance better is used (monthly beats one-off, then the larger amount); otherwise the answer is the current allowance and the code stays unused.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] installId (required):
  ///
  /// * [InviteRequest] inviteRequest (required):
  Future<Response> redeemInviteWithHttpInfo(
    String installId,
    InviteRequest inviteRequest, {
    Future<void>? abortTrigger,
  }) async {
    // ignore: prefer_const_declarations
    final path =
        r'/v1/installs/{installId}/invite'.replaceAll('{installId}', installId);

    // ignore: prefer_final_locals
    Object? postBody = inviteRequest;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    const contentTypes = <String>['application/json'];

    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Redeem an invite code for a registered install
  ///
  /// Only a code that makes the allowance better is used (monthly beats one-off, then the larger amount); otherwise the answer is the current allowance and the code stays unused.
  ///
  /// Parameters:
  ///
  /// * [String] installId (required):
  ///
  /// * [InviteRequest] inviteRequest (required):
  Future<InviteResponse?> redeemInvite(
    String installId,
    InviteRequest inviteRequest, {
    Future<void>? abortTrigger,
  }) async {
    final response = await redeemInviteWithHttpInfo(
      installId,
      inviteRequest,
      abortTrigger: abortTrigger,
    );
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty &&
        response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(
        await _decodeBodyBytes(response),
        'InviteResponse',
      ) as InviteResponse;
    }
    return null;
  }

  /// Register an install, or rotate its key
  ///
  /// A new install gets an OpenRouter key for an invite code or, without one, a verified attestation (the starter). A known install that sends its install secret as a bearer token gets a new key; the old one is deleted.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [RegisterRequest] registerRequest (required):
  Future<Response> registerInstallWithHttpInfo(
    RegisterRequest registerRequest, {
    Future<void>? abortTrigger,
  }) async {
    // ignore: prefer_const_declarations
    final path = r'/v1/installs';

    // ignore: prefer_final_locals
    Object? postBody = registerRequest;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    const contentTypes = <String>['application/json'];

    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Register an install, or rotate its key
  ///
  /// A new install gets an OpenRouter key for an invite code or, without one, a verified attestation (the starter). A known install that sends its install secret as a bearer token gets a new key; the old one is deleted.
  ///
  /// Parameters:
  ///
  /// * [RegisterRequest] registerRequest (required):
  Future<RegisterResponse?> registerInstall(
    RegisterRequest registerRequest, {
    Future<void>? abortTrigger,
  }) async {
    final response = await registerInstallWithHttpInfo(
      registerRequest,
      abortTrigger: abortTrigger,
    );
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty &&
        response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(
        await _decodeBodyBytes(response),
        'RegisterResponse',
      ) as RegisterResponse;
    }
    return null;
  }
}
