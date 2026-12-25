// SPDX-License-Identifier: AGPL-3.0-or-later
// Store payloads signed by test keys: a JWS chain shaped like Apple's (an ES256 leaf with Apple's receipt-signing marker
// ← an intermediate with the WWDR marker ← a root, P-384 above the leaf) around the payload shapes Apple documents
// (JWSTransactionDecodedPayload, responseBodyV2DecodedPayload), and Google's OIDC tokens (RS256 with a JWKS).
import { toBase64, toBase64Url } from '../../src/adapters/bytes.ts';
import { certificate, octets, oid, party, pem, seq } from './test_ca.ts';

export const SIGNED_AT = new Date('2027-01-15T10:00:00Z');
const DAY = 86_400_000;

export interface AppleChain {
  rootPem: string;
  sign(payload: unknown, options?: { leafMarker?: boolean; stranger?: boolean }): Promise<string>;
}

const marker = (dotted: string) => seq(oid(dotted), octets(Uint8Array.of(0x05, 0x00)));

export async function appleChain(): Promise<AppleChain> {
  const root = await party('P-384', 'Test Apple Root CA - G3');
  const intermediate = await party('P-384', 'Test Apple Worldwide Developer Relations CA - G6');
  const leaf = await party('P-256', 'Test Prod ECC Mac App Store and iTunes Store Receipt Signing');
  const stranger = await party('P-384', 'Test Apple Worldwide Developer Relations CA - G6');
  const window = { notBefore: new Date(SIGNED_AT.getTime() - 100 * DAY), notAfter: new Date(SIGNED_AT.getTime() + 1000 * DAY) };
  const rootCert = await certificate(root, root, { ca: true, ...window });
  const intermediateCert = await certificate(intermediate, root, { ca: true, ...window, extensions: [marker('1.2.840.113635.100.6.2.1')] });
  const strangerCert = await certificate(stranger, stranger, { ca: true, ...window, extensions: [marker('1.2.840.113635.100.6.2.1')] });
  const leafCert = async (issuer: typeof intermediate, withMarker: boolean) =>
    certificate(leaf, issuer, { ca: false, ...window, extensions: withMarker ? [marker('1.2.840.113635.100.6.11.1')] : [] });
  return {
    rootPem: pem(rootCert),
    async sign(payload, options = {}) {
      const chain = options.stranger
        ? [await leafCert(stranger, true), strangerCert, rootCert]
        : [await leafCert(intermediate, options.leafMarker ?? true), intermediateCert, rootCert];
      const header = toBase64Url(new TextEncoder().encode(JSON.stringify({ alg: 'ES256', x5c: chain.map(toBase64) })));
      const body = toBase64Url(new TextEncoder().encode(JSON.stringify(payload)));
      const signature = new Uint8Array(
        await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, leaf.keys.privateKey, new TextEncoder().encode(`${header}.${body}`)),
      );
      return `${header}.${body}.${toBase64Url(signature)}`;
    },
  };
}

/** Apple's documented JWSTransactionDecodedPayload of an auto-renewable subscription (fields the service reads and some it doesn't). */
export function appleTransaction(over: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    transactionId: '2000000812345678',
    originalTransactionId: '2000000800000001',
    webOrderLineItemId: '2000000099999999',
    bundleId: 'app.example.test',
    productId: 'kritzel_ai_monthly',
    subscriptionGroupIdentifier: '21000000',
    purchaseDate: SIGNED_AT.getTime() - DAY,
    originalPurchaseDate: SIGNED_AT.getTime() - DAY,
    expiresDate: SIGNED_AT.getTime() + 30 * DAY,
    quantity: 1,
    type: 'Auto-Renewable Subscription',
    inAppOwnershipType: 'PURCHASED',
    signedDate: SIGNED_AT.getTime(),
    environment: 'Production',
    transactionReason: 'PURCHASE',
    storefront: 'DEU',
    storefrontId: '143443',
    price: 1990,
    currency: 'EUR',
    ...over,
  };
}

export interface GoogleSigner {
  jwks: { keys: JsonWebKey[] };
  token(claims: Record<string, unknown>, kid?: string): Promise<string>;
}

export async function googleSigner(): Promise<GoogleSigner> {
  const keys = (await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: Uint8Array.of(1, 0, 1), hash: 'SHA-256' },
    true,
    ['sign', 'verify'],
  )) as CryptoKeyPair;
  const jwk = (await crypto.subtle.exportKey('jwk', keys.publicKey)) as JsonWebKey;
  return {
    jwks: { keys: [{ ...jwk, kid: 'test-kid', alg: 'RS256', use: 'sig' } as JsonWebKey] },
    async token(claims, kid = 'test-kid') {
      const header = toBase64Url(new TextEncoder().encode(JSON.stringify({ alg: 'RS256', kid, typ: 'JWT' })));
      const body = toBase64Url(new TextEncoder().encode(JSON.stringify(claims)));
      const signature = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', keys.privateKey, new TextEncoder().encode(`${header}.${body}`)));
      return `${header}.${body}.${toBase64Url(signature)}`;
    },
  };
}
