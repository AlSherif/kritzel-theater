// SPDX-License-Identifier: AGPL-3.0-or-later
// A small CBOR decoder (RFC 8949) for App Attest's attestation object: unsigned and negative integers, byte and text
// strings, arrays, maps, tags (their content), and false/true/null. Indefinite lengths and floats are refused; so are
// nesting deeper than 16 and trailing bytes. Enough for Apple's format, nothing more.

export type CborValue = number | bigint | Uint8Array | string | boolean | null | CborValue[] | Map<CborValue, CborValue>;

export class CborError extends Error {}

export function decodeCbor(bytes: Uint8Array): CborValue {
  const reader = { bytes, offset: 0 };
  const value = readItem(reader, 0);
  if (reader.offset !== bytes.length) throw new CborError('trailing bytes');
  return value;
}

interface Reader {
  bytes: Uint8Array;
  offset: number;
}

function take(reader: Reader, count: number): Uint8Array {
  if (count < 0 || reader.offset + count > reader.bytes.length) throw new CborError('truncated');
  const out = reader.bytes.subarray(reader.offset, reader.offset + count);
  reader.offset += count;
  return out;
}

function readLength(reader: Reader, info: number): number | bigint {
  if (info < 24) return info;
  if (info === 24) return take(reader, 1)[0]!;
  if (info === 25) {
    const b = take(reader, 2);
    return (b[0]! << 8) | b[1]!;
  }
  if (info === 26) {
    const b = take(reader, 4);
    return ((b[0]! << 24) >>> 0) + (b[1]! << 16) + (b[2]! << 8) + b[3]!;
  }
  if (info === 27) {
    const b = take(reader, 8);
    let value = 0n;
    for (const byte of b) value = (value << 8n) | BigInt(byte);
    return value <= BigInt(Number.MAX_SAFE_INTEGER) ? Number(value) : value;
  }
  throw new CborError('unsupported length');
}

function size(length: number | bigint): number {
  if (typeof length === 'bigint') throw new CborError('too long');
  return length;
}

function readItem(reader: Reader, depth: number): CborValue {
  if (depth > 16) throw new CborError('too deep');
  const initial = take(reader, 1)[0]!;
  const major = initial >> 5;
  const info = initial & 0x1f;
  if (info === 31) throw new CborError('indefinite length');
  switch (major) {
    case 0:
      return readLength(reader, info);
    case 1: {
      const n = readLength(reader, info);
      return typeof n === 'bigint' ? -1n - n : -1 - n;
    }
    case 2:
      return take(reader, size(readLength(reader, info))).slice();
    case 3:
      return new TextDecoder('utf-8', { fatal: true }).decode(take(reader, size(readLength(reader, info))));
    case 4: {
      const count = size(readLength(reader, info));
      const items: CborValue[] = [];
      for (let i = 0; i < count; i++) items.push(readItem(reader, depth + 1));
      return items;
    }
    case 5: {
      const count = size(readLength(reader, info));
      const map = new Map<CborValue, CborValue>();
      for (let i = 0; i < count; i++) {
        const key = readItem(reader, depth + 1);
        map.set(key, readItem(reader, depth + 1));
      }
      return map;
    }
    case 6:
      readLength(reader, info);
      return readItem(reader, depth + 1);
    default:
      if (info === 20) return false;
      if (info === 21) return true;
      if (info === 22) return null;
      throw new CborError('unsupported simple value');
  }
}
