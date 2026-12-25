// SPDX-License-Identifier: AGPL-3.0-or-later
// The Secrets port with Web Crypto: HMAC-SHA-256 with the host's pepper (INSTALL_PEPPER), random values, comparison.
import type { Secrets } from '../ports.ts';
import { equalBytes, toBase64Url, toHex } from './bytes.ts';

export class PepperedSecrets implements Secrets {
  private readonly key: Promise<CryptoKey>;

  constructor(pepper: string) {
    if (pepper.length < 32) throw new Error('INSTALL_PEPPER must be at least 32 characters');
    this.key = crypto.subtle.importKey('raw', new TextEncoder().encode(pepper), { name: 'HMAC', hash: 'SHA-256' }, false, [
      'sign',
    ]);
  }

  async hash(purpose: 'install' | 'secret' | 'invite' | 'store' | 'rate', value: string): Promise<string> {
    const mac = await crypto.subtle.sign('HMAC', await this.key, new TextEncoder().encode(`${purpose}:${value}`));
    return toHex(new Uint8Array(mac));
  }

  random(): string {
    return toBase64Url(crypto.getRandomValues(new Uint8Array(32)));
  }

  same(a: string, b: string): boolean {
    const encoder = new TextEncoder();
    return equalBytes(encoder.encode(a), encoder.encode(b));
  }
}
