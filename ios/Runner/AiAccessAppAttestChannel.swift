// SPDX-License-Identifier: AGPL-3.0-or-later

import DeviceCheck
import Flutter

/// Apple App Attest for Kritzel AI's registration (plan kritzel-ai-provider, ADR-0027), for
/// `ai_access`'s `kritzel_ai` part (`lib/features/ai_access/kritzel_ai/data/platform_attestation.dart`).
///
/// Methods on `kritzel/ai_access/app_attest` (native code home rule, architecture §8: logs
/// nothing, opens no connection of its own; Apple's attestation service is reached by the
/// system):
/// - `isSupported`: whether this device offers App Attest (never on a simulator);
/// - `generateKey`: a new attested-key id (base64);
/// - `attestKey`: `{keyId, clientDataHash}` (the SHA-256 of the challenge's UTF-8 bytes, made by
///   the Dart side), answers the attestation object (base64);
/// - `generateAssertion`: `{keyId, clientDataHash}`, answers an assertion (base64), for the later
///   calls' assertion (not checked by the service yet: a follow-up).
/// Errors answer a `FlutterError` with the code `appAttest` and no content.
enum AiAccessAppAttestChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "kritzel/ai_access/app_attest", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let service = DCAppAttestService.shared
      switch call.method {
      case "isSupported":
        result(service.isSupported)
      case "generateKey":
        guard service.isSupported else { return result(unsupported()) }
        service.generateKey { keyId, error in
          DispatchQueue.main.async {
            if let keyId, error == nil { result(keyId) } else { result(failed()) }
          }
        }
      case "attestKey":
        guard service.isSupported else { return result(unsupported()) }
        guard let (keyId, hash) = arguments(call) else { return result(badArguments()) }
        service.attestKey(keyId, clientDataHash: hash) { attestation, error in
          DispatchQueue.main.async {
            if let attestation, error == nil {
              result(attestation.base64EncodedString())
            } else {
              result(failed())
            }
          }
        }
      case "generateAssertion":
        guard service.isSupported else { return result(unsupported()) }
        guard let (keyId, hash) = arguments(call) else { return result(badArguments()) }
        service.generateAssertion(keyId, clientDataHash: hash) { assertion, error in
          DispatchQueue.main.async {
            if let assertion, error == nil {
              result(assertion.base64EncodedString())
            } else {
              result(failed())
            }
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func arguments(_ call: FlutterMethodCall) -> (String, Data)? {
    guard let args = call.arguments as? [String: Any],
      let keyId = args["keyId"] as? String,
      let hash = args["clientDataHash"] as? FlutterStandardTypedData
    else { return nil }
    return (keyId, hash.data)
  }

  private static func unsupported() -> FlutterError {
    FlutterError(code: "appAttest", message: "unsupported", details: nil)
  }

  private static func failed() -> FlutterError {
    FlutterError(code: "appAttest", message: "failed", details: nil)
  }

  private static func badArguments() -> FlutterError {
    FlutterError(code: "appAttest", message: "arguments", details: nil)
  }
}
