// SPDX-License-Identifier: AGPL-3.0-or-later
// The PlayIntegrityVerifier port on Google's decode API (POST https://playintegrity.googleapis.com/v1/{package}:
// decodeIntegrityToken), authorised with a service account's OAuth token (JWT bearer grant, RS256 with Web Crypto).
// Needs the owner's Google Cloud project and service account (owner step e); until then it answers "unavailable".
// Never called in tests (a fake fetch records the shapes).
import type { PlayIntegrityVerifier } from '../ports.ts';
import { googleAccessToken } from './google_auth.ts';
import type { Fetch } from './google_auth.ts';

export interface PlayIntegrityConfig {
  packageName: string;
  /** The service account's JSON key (client_email, private_key); null when not configured. */
  serviceAccount: { client_email: string; private_key: string } | null;
  /** How old a token's request may be (ms). */
  maxAgeMs?: number;
}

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
      const accessToken = await googleAccessToken(this.config.serviceAccount, SCOPE, this.fetchFn, this.now());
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
}
