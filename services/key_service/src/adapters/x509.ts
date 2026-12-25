// SPDX-License-Identifier: AGPL-3.0-or-later
// A minimal DER reader and X.509 certificate check for App Attest (Apple's chain is ECDSA on P-256 and P-384): parse a
// certificate, check its validity period, issuer name and signature with Web Crypto, and read one extension. No
// third-party ASN.1 library: the shipped dependencies stay within the licence allowlist.
import { concat, equalBytes, fromBase64 } from './bytes.ts';

export class DerError extends Error {}

export interface Tlv {
  tag: number;
  /** The whole element: header and value. */
  all: Uint8Array;
  value: Uint8Array;
}

export function readTlv(bytes: Uint8Array, offset = 0): Tlv & { end: number } {
  if (offset + 2 > bytes.length) throw new DerError('truncated');
  const tag = bytes[offset]!;
  if ((tag & 0x1f) === 0x1f) throw new DerError('high tag numbers are not used here');
  let length = bytes[offset + 1]!;
  let header = 2;
  if (length & 0x80) {
    const count = length & 0x7f;
    if (count === 0 || count > 4) throw new DerError('bad length');
    if (offset + 2 + count > bytes.length) throw new DerError('truncated');
    length = 0;
    for (let i = 0; i < count; i++) length = length * 256 + bytes[offset + 2 + i]!;
    header += count;
  }
  const end = offset + header + length;
  if (end > bytes.length) throw new DerError('truncated');
  return { tag, all: bytes.subarray(offset, end), value: bytes.subarray(offset + header, end), end };
}

/** The elements inside a constructed element's value. */
export function children(value: Uint8Array): Tlv[] {
  const out: Tlv[] = [];
  let offset = 0;
  while (offset < value.length) {
    const tlv = readTlv(value, offset);
    out.push(tlv);
    offset = tlv.end;
  }
  return out;
}

export function oidToString(value: Uint8Array): string {
  if (value.length === 0) throw new DerError('empty oid');
  const parts: number[] = [Math.floor(value[0]! / 40), value[0]! % 40];
  let n = 0;
  for (let i = 1; i < value.length; i++) {
    n = n * 128 + (value[i]! & 0x7f);
    if (!(value[i]! & 0x80)) {
      parts.push(n);
      n = 0;
    }
  }
  return parts.join('.');
}

function parseTime(tlv: Tlv): Date {
  const text = new TextDecoder().decode(tlv.value);
  let match: RegExpMatchArray | null;
  if (tlv.tag === 0x17 && (match = text.match(/^(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z$/))) {
    const yy = Number(match[1]);
    return new Date(Date.UTC(yy < 50 ? 2000 + yy : 1900 + yy, Number(match[2]) - 1, Number(match[3]), Number(match[4]), Number(match[5]), Number(match[6])));
  }
  if (tlv.tag === 0x18 && (match = text.match(/^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})Z$/))) {
    return new Date(Date.UTC(Number(match[1]), Number(match[2]) - 1, Number(match[3]), Number(match[4]), Number(match[5]), Number(match[6])));
  }
  throw new DerError('bad time');
}

const SIGNATURE_HASH: Record<string, 'SHA-256' | 'SHA-384'> = {
  '1.2.840.10045.4.3.2': 'SHA-256',
  '1.2.840.10045.4.3.3': 'SHA-384',
};
const CURVES: Record<string, { name: 'P-256' | 'P-384'; size: number }> = {
  '1.2.840.10045.3.1.7': { name: 'P-256', size: 32 },
  '1.3.132.0.34': { name: 'P-384', size: 48 },
};

export interface Certificate {
  tbs: Uint8Array;
  signatureHash: 'SHA-256' | 'SHA-384';
  /** The DER ECDSA signature (SEQUENCE of r and s). */
  signature: Uint8Array;
  issuer: Uint8Array;
  subject: Uint8Array;
  notBefore: Date;
  notAfter: Date;
  /** The whole SubjectPublicKeyInfo. */
  spki: Uint8Array;
  curve: { name: 'P-256' | 'P-384'; size: number };
  /** The public key's bytes (an uncompressed EC point). */
  publicKey: Uint8Array;
  /** Extension values (the OCTET STRING's content) by OID. */
  extensions: Map<string, Uint8Array>;
}

export function parseCertificate(der: Uint8Array): Certificate {
  const outer = readTlv(der);
  if (outer.tag !== 0x30 || outer.end !== der.length) throw new DerError('not a certificate');
  const [tbsTlv, algTlv, sigTlv] = children(outer.value);
  if (!tbsTlv || !algTlv || !sigTlv || sigTlv.tag !== 0x03) throw new DerError('not a certificate');
  const signatureHash = SIGNATURE_HASH[oidToString(children(algTlv.value)[0]!.value)];
  if (!signatureHash) throw new DerError('unsupported signature algorithm');
  const fields = children(tbsTlv.value);
  let i = fields[0]?.tag === 0xa0 ? 1 : 0; // explicit version
  i += 2; // serial number, signature algorithm
  const issuer = fields[i++];
  const validity = fields[i++];
  const subject = fields[i++];
  const spki = fields[i++];
  if (!issuer || !validity || !subject || !spki) throw new DerError('incomplete certificate');
  const [notBefore, notAfter] = children(validity.value);
  const [spkiAlg, spkiKey] = children(spki.value);
  const curveOid = children(spkiAlg!.value)[1];
  const curve = curveOid ? CURVES[oidToString(curveOid.value)] : undefined;
  if (!curve || !spkiKey || spkiKey.tag !== 0x03) throw new DerError('unsupported public key');
  const extensions = new Map<string, Uint8Array>();
  for (const field of fields.slice(i)) {
    if (field.tag !== 0xa3) continue;
    for (const extension of children(children(field.value)[0]!.value)) {
      const parts = children(extension.value);
      const value = parts[parts.length - 1]!;
      extensions.set(oidToString(parts[0]!.value), value.value);
    }
  }
  return {
    tbs: tbsTlv.all,
    signatureHash,
    signature: sigTlv.value.subarray(1),
    issuer: issuer.all,
    subject: subject.all,
    notBefore: parseTime(notBefore!),
    notAfter: parseTime(notAfter!),
    spki: spki.all,
    curve,
    publicKey: spkiKey.value.subarray(1),
    extensions,
  };
}

export function pemToDer(pem: string): Uint8Array {
  const body = pem.replace(/-----BEGIN CERTIFICATE-----|-----END CERTIFICATE-----/g, '').replace(/\s+/g, '');
  if (body === '') throw new DerError('empty PEM');
  return fromBase64(body);
}

/** DER INTEGER content → a fixed-size unsigned big-endian number. */
function integerBytes(value: Uint8Array, size: number): Uint8Array {
  let start = 0;
  while (start < value.length - 1 && value[start] === 0) start++;
  const trimmed = value.subarray(start);
  if (trimmed.length > size) throw new DerError('integer too large');
  return concat(new Uint8Array(size - trimmed.length), trimmed);
}

/** Whether `issuer`'s key signed `cert` (Web Crypto wants r‖s, X.509 carries a DER SEQUENCE). */
export async function signedBy(cert: Certificate, issuer: Certificate): Promise<boolean> {
  if (!equalBytes(cert.issuer, issuer.subject)) return false;
  try {
    const [r, s] = children(readTlv(cert.signature).value);
    if (!r || !s) return false;
    const raw = concat(integerBytes(r.value, issuer.curve.size), integerBytes(s.value, issuer.curve.size));
    const key = await crypto.subtle.importKey('spki', issuer.spki, { name: 'ECDSA', namedCurve: issuer.curve.name }, false, [
      'verify',
    ]);
    return await crypto.subtle.verify({ name: 'ECDSA', hash: cert.signatureHash }, key, raw, cert.tbs);
  } catch {
    return false;
  }
}

/** Whether a CA certificate (basicConstraints cA = true). */
export function isCa(cert: Certificate): boolean {
  const value = cert.extensions.get('2.5.29.19');
  if (!value) return false;
  const fields = children(readTlv(value).value);
  return fields[0]?.tag === 0x01 && fields[0].value[0] !== 0;
}

export function validAt(cert: Certificate, at: Date): boolean {
  return cert.notBefore.getTime() <= at.getTime() && at.getTime() <= cert.notAfter.getTime();
}
