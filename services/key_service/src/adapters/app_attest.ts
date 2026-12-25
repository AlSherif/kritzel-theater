// SPDX-License-Identifier: AGPL-3.0-or-later
// The AppAttestVerifier port: Apple's documented steps for validating an attestation ("Validating apps that connect
// to your server"), done locally against Apple's App Attestation Root CA; no call to Apple. The app attests a key with
// clientDataHash = SHA-256 of the UTF-8 bytes of a challenge from GET /v1/challenge.
import type { AppAttestVerifier, Verdict } from '../ports.ts';
import { equalBytes, fromBase64, sha256, concat } from './bytes.ts';
import { decodeCbor } from './cbor.ts';
import { children, isCa, parseCertificate, pemToDer, readTlv, signedBy, validAt } from './x509.ts';
import type { Certificate } from './x509.ts';

export interface AppAttestConfig {
  /** Team id and bundle id, e.g. "ABCDE12345.app.example". */
  appId: string;
  environment: 'production' | 'development';
  /** Apple's App Attestation Root CA as PEM; empty means not configured (every attestation is "unavailable"). */
  rootPem: string;
}

const NONCE_OID = '1.2.840.113635.100.8.2';
const AAGUID = {
  production: concat(new TextEncoder().encode('appattest'), new Uint8Array(7)),
  development: new TextEncoder().encode('appattestdevelop'),
};

export class AppleAppAttestVerifier implements AppAttestVerifier {
  private readonly config: AppAttestConfig;
  private readonly now: () => Date;

  constructor(config: AppAttestConfig, now: () => Date = () => new Date()) {
    this.config = config;
    this.now = now;
  }

  async verify(attestation: { keyId: string; attestationObject: string; challenge: string }): Promise<Verdict> {
    if (this.config.rootPem.trim() === '') return { ok: false, reason: 'unavailable' };
    let root: Certificate;
    try {
      root = parseCertificate(pemToDer(this.config.rootPem));
    } catch {
      return { ok: false, reason: 'unavailable' };
    }
    try {
      return (await this.check(root, attestation)) ? { ok: true } : { ok: false, reason: 'invalid' };
    } catch {
      return { ok: false, reason: 'invalid' };
    }
  }

  private async check(root: Certificate, attestation: { keyId: string; attestationObject: string; challenge: string }): Promise<boolean> {
    const object = decodeCbor(fromBase64(attestation.attestationObject));
    if (!(object instanceof Map) || object.get('fmt') !== 'apple-appattest') return false;
    const statement = object.get('attStmt');
    const authData = object.get('authData');
    if (!(statement instanceof Map) || !(authData instanceof Uint8Array)) return false;
    const x5c = statement.get('x5c');
    if (!Array.isArray(x5c) || x5c.length < 2 || !x5c.every((c) => c instanceof Uint8Array)) return false;

    // 1. The chain: credential certificate ← intermediate ← Apple's root, each valid now.
    const now = this.now();
    const credential = parseCertificate(x5c[0] as Uint8Array);
    const intermediate = parseCertificate(x5c[1] as Uint8Array);
    if (![credential, intermediate, root].every((c) => validAt(c, now))) return false;
    if (!isCa(intermediate) || !(await signedBy(intermediate, root)) || !(await signedBy(credential, intermediate))) return false;

    // 2.–4. The nonce in the credential certificate is SHA-256(authData ‖ SHA-256(challenge)).
    const clientDataHash = await sha256(attestation.challenge);
    const nonce = await sha256(concat(authData, clientDataHash));
    const extension = credential.extensions.get(NONCE_OID);
    if (!extension || !equalBytes(nonceIn(extension), nonce)) return false;

    // 5. The key id is SHA-256 of the credential certificate's public key.
    const keyId = fromBase64(attestation.keyId);
    if (!equalBytes(await sha256(credential.publicKey), keyId)) return false;

    // 6.–9. Authenticator data: RP id hash = SHA-256(app id), counter 0, the environment's AAGUID, credential id = key id.
    if (authData.length < 55) return false;
    if (!equalBytes(authData.subarray(0, 32), await sha256(this.config.appId))) return false;
    const counter = new DataView(authData.buffer, authData.byteOffset + 33, 4).getUint32(0);
    if (counter !== 0) return false;
    if (!equalBytes(authData.subarray(37, 53), AAGUID[this.config.environment])) return false;
    const idLength = (authData[53]! << 8) | authData[54]!;
    if (authData.length < 55 + idLength) return false;
    return equalBytes(authData.subarray(55, 55 + idLength), keyId);
  }
}

/** The extension's value: SEQUENCE { [1] EXPLICIT OCTET STRING nonce }. */
function nonceIn(extension: Uint8Array): Uint8Array {
  const tagged = children(readTlv(extension).value).find((t) => t.tag === 0xa1);
  if (!tagged) return new Uint8Array();
  const octets = readTlv(tagged.value);
  return octets.tag === 0x04 ? octets.value : new Uint8Array();
}
