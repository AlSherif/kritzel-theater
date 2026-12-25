// SPDX-License-Identifier: AGPL-3.0-or-later
// The Play Integrity adapter: the OAuth token request (a JWT signed with a test service account's key) and the decode
// call's shape, then the verdict checks. Google is never called: a fake fetch answers.
import { describe, expect, it } from 'vitest';
import { fromBase64, toBase64 } from '../src/adapters/bytes.ts';
import { GooglePlayIntegrityVerifier } from '../src/adapters/play_integrity.ts';

const NOW = new Date('2027-01-15T10:00:00Z');
const PACKAGE = 'app.example.test';

async function testAccount() {
  const keys = (await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: Uint8Array.of(1, 0, 1), hash: 'SHA-256' },
    true,
    ['sign', 'verify'],
  )) as CryptoKeyPair;
  const pkcs8 = new Uint8Array((await crypto.subtle.exportKey('pkcs8', keys.privateKey)) as ArrayBuffer);
  const pem = `-----BEGIN PRIVATE KEY-----\n${toBase64(pkcs8).replace(/(.{64})/g, '$1\n')}\n-----END PRIVATE KEY-----\n`;
  return { account: { client_email: 'verifier@test.iam.example', private_key: pem }, publicKey: keys.publicKey };
}

function payload(over: Record<string, unknown> = {}) {
  return {
    requestDetails: { requestPackageName: PACKAGE, nonce: 'the-challenge', timestampMillis: String(NOW.getTime() - 5_000) },
    appIntegrity: { appRecognitionVerdict: 'PLAY_RECOGNIZED', packageName: PACKAGE },
    deviceIntegrity: { deviceRecognitionVerdict: ['MEETS_DEVICE_INTEGRITY'] },
    ...over,
  };
}

function google(decoded: unknown, decodeStatus = 200) {
  const requests: { url: string; init: RequestInit }[] = [];
  const fetchFn = async (url: string, init: RequestInit) => {
    requests.push({ url, init });
    if (url === 'https://oauth2.googleapis.com/token') return Response.json({ access_token: 'ya29.test', expires_in: 3600 });
    return Response.json({ tokenPayloadExternal: decoded }, { status: decodeStatus });
  };
  return { requests, fetchFn };
}

describe('GooglePlayIntegrityVerifier', () => {
  it('gets a token with a signed JWT, decodes the integrity token and returns its nonce', async () => {
    const { account, publicKey } = await testAccount();
    const g = google(payload());
    const verifier = new GooglePlayIntegrityVerifier({ packageName: PACKAGE, serviceAccount: account }, g.fetchFn, () => NOW);
    expect(await verifier.verify('integrity-token')).toEqual({ ok: true, nonce: 'the-challenge' });

    const [tokenRequest, decodeRequest] = g.requests;
    const form = new URLSearchParams(String(tokenRequest!.init.body));
    expect(form.get('grant_type')).toBe('urn:ietf:params:oauth:grant-type:jwt-bearer');
    const [header, claims, signature] = form.get('assertion')!.split('.');
    expect(JSON.parse(new TextDecoder().decode(fromBase64(header!)))).toEqual({ alg: 'RS256', typ: 'JWT' });
    expect(JSON.parse(new TextDecoder().decode(fromBase64(claims!)))).toEqual({
      iss: 'verifier@test.iam.example',
      scope: 'https://www.googleapis.com/auth/playintegrity',
      aud: 'https://oauth2.googleapis.com/token',
      iat: NOW.getTime() / 1000,
      exp: NOW.getTime() / 1000 + 600,
    });
    expect(
      await crypto.subtle.verify('RSASSA-PKCS1-v1_5', publicKey, fromBase64(signature!), new TextEncoder().encode(`${header}.${claims}`)),
    ).toBe(true);

    expect(decodeRequest!.url).toBe(`https://playintegrity.googleapis.com/v1/${PACKAGE}:decodeIntegrityToken`);
    expect(new Headers(decodeRequest!.init.headers).get('Authorization')).toBe('Bearer ya29.test');
    expect(JSON.parse(String(decodeRequest!.init.body))).toEqual({ integrityToken: 'integrity-token' });
  });

  it('is unavailable without a service account or when Google fails', async () => {
    expect(await new GooglePlayIntegrityVerifier({ packageName: PACKAGE, serviceAccount: null }).verify('t')).toEqual({ ok: false, reason: 'unavailable' });
    const { account } = await testAccount();
    const g = google({}, 503);
    expect(await new GooglePlayIntegrityVerifier({ packageName: PACKAGE, serviceAccount: account }, g.fetchFn, () => NOW).verify('t')).toEqual({
      ok: false,
      reason: 'unavailable',
    });
  });

  const refused: [string, Record<string, unknown>][] = [
    ['another package', { requestDetails: { requestPackageName: 'other.app', nonce: 'n', timestampMillis: String(NOW.getTime()) } }],
    ['an app Play does not recognise', { appIntegrity: { appRecognitionVerdict: 'UNRECOGNIZED_VERSION', packageName: PACKAGE } }],
    ['a device without integrity', { deviceIntegrity: { deviceRecognitionVerdict: [] } }],
    ['an old request', { requestDetails: { requestPackageName: PACKAGE, nonce: 'n', timestampMillis: String(NOW.getTime() - 11 * 60_000) } }],
    ['no nonce', { requestDetails: { requestPackageName: PACKAGE, timestampMillis: String(NOW.getTime()) } }],
  ];
  for (const [what, over] of refused) {
    it(`refuses ${what}`, async () => {
      const { account } = await testAccount();
      const g = google(payload(over));
      expect(await new GooglePlayIntegrityVerifier({ packageName: PACKAGE, serviceAccount: account }, g.fetchFn, () => NOW).verify('t')).toEqual({
        ok: false,
        reason: 'invalid',
      });
    });
  }

  it('refuses a token Google calls malformed', async () => {
    const { account } = await testAccount();
    const g = google({}, 400);
    expect(await new GooglePlayIntegrityVerifier({ packageName: PACKAGE, serviceAccount: account }, g.fetchFn, () => NOW).verify('t')).toEqual({
      ok: false,
      reason: 'invalid',
    });
  });
});
