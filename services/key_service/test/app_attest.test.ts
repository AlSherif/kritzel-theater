// SPDX-License-Identifier: AGPL-3.0-or-later
// App Attest verification against test vectors from a test CA (test/support/test_ca.ts): the valid case, then each of
// Apple's steps broken once.
import { describe, expect, it } from 'vitest';
import { AppleAppAttestVerifier } from '../src/adapters/app_attest.ts';
import { CborError, decodeCbor } from '../src/adapters/cbor.ts';
import { ATTEST_AT, encodeCbor, makeAttestation } from './support/test_ca.ts';
import type { AttestationOptions } from './support/test_ca.ts';

const APP_ID = 'TEAMID1234.app.example.test';

async function verdict(options: AttestationOptions = {}, config: { environment?: 'production' | 'development'; appId?: string; rootPem?: string } = {}) {
  const vector = await makeAttestation(options);
  const verifier = new AppleAppAttestVerifier(
    { appId: config.appId ?? APP_ID, environment: config.environment ?? 'production', rootPem: config.rootPem ?? vector.rootPem },
    () => ATTEST_AT,
  );
  return verifier.verify(vector);
}

describe('AppleAppAttestVerifier', () => {
  it('accepts a valid attestation (production and development)', async () => {
    expect(await verdict()).toEqual({ ok: true });
    expect(await verdict({ environment: 'development' }, { environment: 'development' })).toEqual({ ok: true });
  });

  it('is unavailable without Apple\'s root', async () => {
    expect(await verdict({}, { rootPem: '' })).toEqual({ ok: false, reason: 'unavailable' });
    expect(await verdict({}, { rootPem: 'not a pem' })).toEqual({ ok: false, reason: 'unavailable' });
  });

  const broken: [string, AttestationOptions, { environment?: 'production' | 'development'; appId?: string; rootPem?: string }?][] = [
    ['a chain to another root', {}, { rootPem: '' }],
    ['a credential certificate signed by another key', { foreignIssuer: true }],
    ['an expired credential certificate', { expired: true }],
    ['a nonce over another challenge', { nonceChallenge: 'another-challenge' }],
    ['a key id that is not the key\'s hash', { wrongKeyId: true }],
    ['another app id', {}, { appId: 'OTHERTEAM1.app.example.test' }],
    ['a counter above 0', { counter: 1 }],
    ['the development AAGUID in production', { environment: 'development' }],
    ['another format', { fmt: 'packed' }],
  ];
  for (const [what, options, config] of broken) {
    if (what === 'a chain to another root') {
      it(`refuses ${what}`, async () => {
        const other = await makeAttestation();
        expect(await verdict({}, { rootPem: other.rootPem })).toEqual({ ok: false, reason: 'invalid' });
      });
      continue;
    }
    it(`refuses ${what}`, async () => {
      expect(await verdict(options, config ?? {})).toEqual({ ok: false, reason: 'invalid' });
    });
  }

  it('refuses garbage instead of throwing', async () => {
    const vector = await makeAttestation();
    const verifier = new AppleAppAttestVerifier({ appId: APP_ID, environment: 'production', rootPem: vector.rootPem }, () => ATTEST_AT);
    expect(await verifier.verify({ ...vector, attestationObject: 'AAAA' })).toEqual({ ok: false, reason: 'invalid' });
    expect(await verifier.verify({ ...vector, attestationObject: '!!!' })).toEqual({ ok: false, reason: 'invalid' });
  });
});

describe('decodeCbor', () => {
  it('reads what the writer wrote', () => {
    const value = decodeCbor(encodeCbor(new Map([['a', [new Uint8Array([1, 2]), 'x']]])));
    expect(value).toEqual(new Map([['a', [new Uint8Array([1, 2]), 'x']]]));
  });

  it('reads integers, simple values and tags', () => {
    expect(decodeCbor(Uint8Array.of(0x18, 0xff))).toBe(255);
    expect(decodeCbor(Uint8Array.of(0x20))).toBe(-1);
    expect(decodeCbor(Uint8Array.of(0xf5))).toBe(true);
    expect(decodeCbor(Uint8Array.of(0xf6))).toBeNull();
    expect(decodeCbor(Uint8Array.of(0xc1, 0x01))).toBe(1);
  });

  it('refuses truncated, indefinite, trailing and too deep input', () => {
    expect(() => decodeCbor(Uint8Array.of(0x42, 0x01))).toThrow(CborError);
    expect(() => decodeCbor(Uint8Array.of(0x5f))).toThrow(CborError);
    expect(() => decodeCbor(Uint8Array.of(0x01, 0x02))).toThrow(CborError);
    expect(() => decodeCbor(new Uint8Array(40).fill(0x81))).toThrow(CborError);
    expect(() => decodeCbor(Uint8Array.of(0xf9, 0, 0))).toThrow(CborError);
  });
});
