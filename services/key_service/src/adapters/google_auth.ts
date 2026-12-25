// SPDX-License-Identifier: AGPL-3.0-or-later
// A Google OAuth access token for a service account (JWT bearer grant, RS256 with Web Crypto), shared by Play
// Integrity and the Play Developer API. Needs the owner's service account (owner step e).
import { Unavailable } from '../ports.ts';
import { fromBase64, toBase64Url } from './bytes.ts';

export type Fetch = (input: string, init: RequestInit) => Promise<Response>;

export interface ServiceAccount {
  client_email: string;
  private_key: string;
}

const TOKEN_URL = 'https://oauth2.googleapis.com/token';

export async function googleAccessToken(account: ServiceAccount, scope: string, fetchFn: Fetch, now: Date): Promise<string> {
  const issuedAt = Math.floor(now.getTime() / 1000);
  const encode = (value: unknown) => toBase64Url(new TextEncoder().encode(JSON.stringify(value)));
  const unsigned = `${encode({ alg: 'RS256', typ: 'JWT' })}.${encode({
    iss: account.client_email,
    scope,
    aud: TOKEN_URL,
    iat: issuedAt,
    exp: issuedAt + 600,
  })}`;
  const pkcs8 = fromBase64(account.private_key.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, ''));
  const key = await crypto.subtle.importKey('pkcs8', pkcs8, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const signature = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned)));
  const response = await fetchFn(TOKEN_URL, {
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
