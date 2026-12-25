// SPDX-License-Identifier: AGPL-3.0-or-later
// A throwaway Google service account (an RSA key made in the test) for the adapters that sign a token request.
import { toBase64 } from '../../src/adapters/bytes.ts';

export async function generateServiceAccount(): Promise<{ client_email: string; private_key: string }> {
  const keys = (await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: Uint8Array.of(1, 0, 1), hash: 'SHA-256' },
    true,
    ['sign', 'verify'],
  )) as CryptoKeyPair;
  const pkcs8 = new Uint8Array((await crypto.subtle.exportKey('pkcs8', keys.privateKey)) as ArrayBuffer);
  const pem = `-----BEGIN PRIVATE KEY-----\n${toBase64(pkcs8).replace(/(.{64})/g, '$1\n')}\n-----END PRIVATE KEY-----\n`;
  return { client_email: 'publisher@test.iam.example', private_key: pem };
}
