// SPDX-License-Identifier: AGPL-3.0-or-later
// The PlayIntegrityVerifier port on Google's decode API (POST https://playintegrity.googleapis.com/v1/{package}:
// decodeIntegrityToken), authorised with a service account's OAuth token (JWT bearer grant, RS256 with Web Crypto).
// Needs the owner's Google Cloud project and service account (owner step e); until then it answers "unavailable".
// Never called in tests (a fake fetch records the shapes).
import { Unavailable } from '../ports.ts';
import type { PlayIntegrityVerifier } from '../ports.ts';
import { fromBase64, toBase64Url } from './bytes.ts';

export interface PlayIntegrityConfig {
  packageName: string;
  /** The service account's JSON key (client_email, private_key); null when not configured. */
  serviceAccount: { client_email: string; private_key: string } | null;
  /** How old a token's request may be (ms). */
  maxAgeMs?: number;
}

type Fetch = (input: string, init: RequestInit) => Promise<Response>;

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPE = 'https://www.googleapis.com/auth/playintegrity';

interface Payload {
  requestDetails?: { requestPackageName?: string; nonce?: string; timestampMillis?: string };
  appIntegrity?: { appRecognitionVerdict?: string; packageName?: string };
  deviceIntegrity?: { deviceRecognitionVerdict?: string[] };
}

export class GooglePlayIntegrityVerifier implements PlayIntegrityVerifier {
  private readonly config: PlayIntegrityConfig;
  private readonly fetchFn: Fetch;
  private readonly now: () => Date;

  constructor(config: PlayIntegrityConfig, fetchFn: Fetch = (input, init) => fetch(input, init), now: () => Date = () => new Date()) {
    this.config = config;
    this.fetchFn = fetchFn;
    this.now = now;
  }

  async verify(token: string): Promise<{ ok: true; nonce: string } | { ok: false; reason: 'invalid' | 'unavailable' }> {
    if (this.config.serviceAccount === null) return { ok: false, reason: 'unavailable' };
    let payload: Payload;
    try {
      const accessToken = await this.accessToken(this.config.serviceAccount);
      const response = await this.fetchFn(
        `https://playintegrity.googleapis.com/v1/${encodeURIComponent(this.config.packageName)}:decodeIntegrityToken`,
        {
          method: 'POST',
          headers: { Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({ integrityToken: token }),
          signal: AbortSignal.timeout(10_000),
        },
      );
      if (response.status === 400) return { ok: false, reason: 'invalid' };
      if (!response.ok) return { ok: false, reason: 'unavailable' };
      payload = ((await response.json()) as { tokenPayloadExternal?: Payload }).tokenPayloadExternal ?? {};
    } catch {
      return { ok: false, reason: 'unavailable' };
    }
    const { requestDetails, appIntegrity, deviceIntegrity } = payload;
    const age = this.now().getTime() - Number(requestDetails?.timestampMillis ?? NaN);
    const fresh = Number.isFinite(age) && age >= -60_000 && age <= (this.config.maxAgeMs ?? 10 * 60_000);
    const ok =
      requestDetails?.requestPackageName === this.config.packageName &&
      appIntegrity?.appRecognitionVerdict === 'PLAY_RECOGNIZED' &&
      appIntegrity.packageName === this.config.packageName &&
      (deviceIntegrity?.deviceRecognitionVerdict ?? []).includes('MEETS_DEVICE_INTEGRITY') &&
      typeof requestDetails.nonce === 'string' &&
      fresh;
    return ok ? { ok: true, nonce: requestDetails!.nonce! } : { ok: false, reason: 'invalid' };
  }

  private async accessToken(account: { client_email: string; private_key: string }): Promise<string> {
    const issuedAt = Math.floor(this.now().getTime() / 1000);
    const encode = (value: unknown) => toBase64Url(new TextEncoder().encode(JSON.stringify(value)));
    const unsigned = `${encode({ alg: 'RS256', typ: 'JWT' })}.${encode({
      iss: account.client_email,
      scope: SCOPE,
      aud: TOKEN_URL,
      iat: issuedAt,
      exp: issuedAt + 600,
    })}`;
    const pkcs8 = fromBase64(account.private_key.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, ''));
    const key = await crypto.subtle.importKey('pkcs8', pkcs8, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
    const signature = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned)));
    const response = await this.fetchFn(TOKEN_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion: `${unsigned}.${toBase64Url(signature)}`,
      }).toString(),
      signal: AbortSignal.timeout(10_000),
    });
    if (!response.ok) throw new Unavailable(`Google token (${response.status})`);
    const body = (await response.json()) as { access_token?: unknown };
    if (typeof body.access_token !== 'string') throw new Unavailable('Google token (shape)');
    return body.access_token;
  }
}
