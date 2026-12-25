// SPDX-License-Identifier: AGPL-3.0-or-later
// App Attest test vectors from a test CA: a root (P-384), an intermediate (P-384) and a credential certificate (P-256)
// made with Web Crypto, and an attestation object built the way Apple documents it. Options break one step at a time.
import { concat, sha256, toBase64 } from '../../src/adapters/bytes.ts';

// --- a small DER writer ---
function length(n: number): Uint8Array {
  if (n < 0x80) return Uint8Array.of(n);
  const bytes: number[] = [];
  while (n > 0) {
    bytes.unshift(n & 0xff);
    n >>= 8;
  }
  return Uint8Array.of(0x80 | bytes.length, ...bytes);
}
const tlv = (tag: number, content: Uint8Array) => concat(Uint8Array.of(tag), length(content.length), content);
export const seq = (...items: Uint8Array[]) => tlv(0x30, concat(...items));
const set = (...items: Uint8Array[]) => tlv(0x31, concat(...items));
const explicit = (n: number, content: Uint8Array) => tlv(0xa0 + n, content);
export const octets = (content: Uint8Array) => tlv(0x04, content);
const bits = (content: Uint8Array) => tlv(0x03, concat(Uint8Array.of(0), content));
const bool = (value: boolean) => tlv(0x01, Uint8Array.of(value ? 0xff : 0));
function integer(bytes: Uint8Array): Uint8Array {
  let start = 0;
  while (start < bytes.length - 1 && bytes[start] === 0) start++;
  const trimmed = bytes.subarray(start);
  return tlv(0x02, trimmed[0]! & 0x80 ? concat(Uint8Array.of(0), trimmed) : trimmed);
}
export function oid(dotted: string): Uint8Array {
  const [a, b, ...rest] = dotted.split('.').map(Number);
  const out = [a! * 40 + b!];
  for (const part of rest) {
    const chunk: number[] = [part & 0x7f];
    let n = part >> 7;
    while (n > 0) {
      chunk.unshift((n & 0x7f) | 0x80);
      n >>= 7;
    }
    out.push(...chunk);
  }
  return tlv(0x06, Uint8Array.from(out));
}
const name = (cn: string) => seq(set(seq(oid('2.5.4.3'), tlv(0x0c, new TextEncoder().encode(cn)))));
function time(date: Date): Uint8Array {
  const iso = date.toISOString();
  const text = iso.slice(2, 4) + iso.slice(5, 7) + iso.slice(8, 10) + iso.slice(11, 13) + iso.slice(14, 16) + iso.slice(17, 19) + 'Z';
  return tlv(0x17, new TextEncoder().encode(text));
}

// --- a small CBOR writer (maps with text keys, text, bytes, arrays) ---
type CborIn = string | Uint8Array | CborIn[] | Map<string, CborIn>;
function head(major: number, n: number): Uint8Array {
  if (n < 24) return Uint8Array.of((major << 5) | n);
  if (n < 0x100) return Uint8Array.of((major << 5) | 24, n);
  if (n < 0x10000) return Uint8Array.of((major << 5) | 25, n >> 8, n & 0xff);
  return Uint8Array.of((major << 5) | 26, (n >>> 24) & 0xff, (n >> 16) & 0xff, (n >> 8) & 0xff, n & 0xff);
}
export function encodeCbor(value: CborIn): Uint8Array {
  if (typeof value === 'string') {
    const bytes = new TextEncoder().encode(value);
    return concat(head(3, bytes.length), bytes);
  }
  if (value instanceof Uint8Array) return concat(head(2, value.length), value);
  if (Array.isArray(value)) return concat(head(4, value.length), ...value.map(encodeCbor));
  return concat(head(5, value.size), ...[...value].flatMap(([k, v]) => [encodeCbor(k), encodeCbor(v)]));
}

// --- keys and certificates ---
type Curve = 'P-256' | 'P-384';
const CURVE_OID: Record<Curve, string> = { 'P-256': '1.2.840.10045.3.1.7', 'P-384': '1.3.132.0.34' };
const SIG: Record<Curve, { oid: string; hash: string; size: number }> = {
  'P-256': { oid: '1.2.840.10045.4.3.2', hash: 'SHA-256', size: 32 },
  'P-384': { oid: '1.2.840.10045.4.3.3', hash: 'SHA-384', size: 48 },
};

export interface Party {
  keys: CryptoKeyPair;
  curve: Curve;
  cn: string;
}

export async function party(curve: Curve, cn: string): Promise<Party> {
  const keys = (await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: curve }, true, ['sign', 'verify'])) as CryptoKeyPair;
  return { keys, curve, cn };
}

export async function certificate(
  subject: Party,
  issuer: Party,
  options: { ca: boolean; notBefore: Date; notAfter: Date; extensions?: Uint8Array[] },
): Promise<Uint8Array> {
  const sig = SIG[issuer.curve];
  const spki = new Uint8Array((await crypto.subtle.exportKey('spki', subject.keys.publicKey)) as ArrayBuffer);
  const extensions = [...(options.extensions ?? [])];
  if (options.ca) extensions.push(seq(oid('2.5.29.19'), bool(true), octets(seq(bool(true)))));
  const tbs = seq(
    explicit(0, integer(Uint8Array.of(2))),
    integer(crypto.getRandomValues(new Uint8Array(8))),
    seq(oid(sig.oid)),
    name(issuer.cn),
    seq(time(options.notBefore), time(options.notAfter)),
    name(subject.cn),
    spki,
    ...(extensions.length > 0 ? [explicit(3, seq(...extensions))] : []),
  );
  const raw = new Uint8Array(await crypto.subtle.sign({ name: 'ECDSA', hash: sig.hash }, issuer.keys.privateKey, tbs));
  const signature = seq(integer(raw.subarray(0, sig.size)), integer(raw.subarray(sig.size)));
  return seq(tbs, seq(oid(sig.oid)), bits(signature));
}

export function pem(der: Uint8Array): string {
  return `-----BEGIN CERTIFICATE-----\n${toBase64(der).replace(/(.{64})/g, '$1\n')}\n-----END CERTIFICATE-----\n`;
}

export interface AttestationOptions {
  appId?: string;
  environment?: 'production' | 'development';
  /** The challenge the nonce is computed from (default: the one returned). */
  nonceChallenge?: string;
  counter?: number;
  /** Sign the credential certificate with another key than the intermediate's. */
  foreignIssuer?: boolean;
  /** The credential certificate's validity ends before `at`. */
  expired?: boolean;
  /** Report a key id that isn't the credential key's hash. */
  wrongKeyId?: boolean;
  fmt?: string;
}

export interface TestAttestation {
  rootPem: string;
  keyId: string;
  attestationObject: string;
  challenge: string;
}

export const ATTEST_AT = new Date('2027-01-15T10:00:00Z');

export async function makeAttestation(options: AttestationOptions = {}): Promise<TestAttestation> {
  const day = 86_400_000;
  const root = await party('P-384', 'Test App Attestation Root CA');
  const intermediate = await party('P-384', 'Test App Attestation CA 1');
  const credential = await party('P-256', 'credential');
  const stranger = await party('P-384', 'Test App Attestation CA 1');
  const challenge = 'Y2hhbGxlbmdlLWZvci10ZXN0cy1vbmx5LTAxMjM0NTY3ODk';

  const point = new Uint8Array((await crypto.subtle.exportKey('raw', credential.keys.publicKey)) as ArrayBuffer);
  const keyIdBytes = await sha256(point);
  const env = options.environment ?? 'production';
  const aaguid = env === 'production' ? concat(new TextEncoder().encode('appattest'), new Uint8Array(7)) : new TextEncoder().encode('appattestdevelop');
  const counter = options.counter ?? 0;
  const authData = concat(
    await sha256(options.appId ?? 'TEAMID1234.app.example.test'),
    Uint8Array.of(0x41),
    Uint8Array.of((counter >>> 24) & 0xff, (counter >> 16) & 0xff, (counter >> 8) & 0xff, counter & 0xff),
    aaguid,
    Uint8Array.of(0, 32),
    keyIdBytes,
    encodeCbor(new Map<string, CborIn>([['k', 'cose-key-not-checked']])),
  );
  const nonce = await sha256(concat(authData, await sha256(options.nonceChallenge ?? challenge)));
  const nonceExtension = seq(oid('1.2.840.113635.100.8.2'), octets(seq(explicit(1, octets(nonce)))));

  const rootCert = await certificate(root, root, { ca: true, notBefore: new Date(ATTEST_AT.getTime() - 400 * day), notAfter: new Date(ATTEST_AT.getTime() + 4000 * day) });
  const intermediateCert = await certificate(intermediate, root, { ca: true, notBefore: new Date(ATTEST_AT.getTime() - 300 * day), notAfter: new Date(ATTEST_AT.getTime() + 3000 * day) });
  const credentialCert = await certificate(credential, options.foreignIssuer ? stranger : intermediate, {
    ca: false,
    notBefore: new Date(ATTEST_AT.getTime() - (options.expired ? 10 : 1) * day),
    notAfter: new Date(ATTEST_AT.getTime() + (options.expired ? -1 : 2) * day),
    extensions: [nonceExtension],
  });
  const object = encodeCbor(
    new Map<string, CborIn>([
      ['fmt', options.fmt ?? 'apple-appattest'],
      ['attStmt', new Map<string, CborIn>([['x5c', [credentialCert, intermediateCert]], ['receipt', new Uint8Array(4)]])],
      ['authData', authData],
    ]),
  );
  return {
    rootPem: pem(rootCert),
    keyId: toBase64(options.wrongKeyId ? await sha256('other') : keyIdBytes),
    attestationObject: toBase64(object),
    challenge,
  };
}
