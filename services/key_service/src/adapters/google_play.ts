// SPDX-License-Identifier: AGPL-3.0-or-later
// Google Play's side of the subscription: the GooglePlayVerifier port on the Play Developer API
// (GET androidpublisher/v3/applications/{package}/purchases/subscriptionsv2/tokens/{token}, a service account with
// the androidpublisher scope), and the PushAuthenticator port for the real-time developer notifications' Pub/Sub push,
// whose OIDC token (RS256, Google's public keys) must name this service's audience. Needs the owner's Play Console and
// Google Cloud set-up (owner step e); until then both answer "unavailable". Never called in tests (fake fetches).
import type { GooglePlayVerifier, PushAuthenticator, StoreTransaction, StoreVerdict, Verdict } from '../ports.ts';
import { dayOf } from '../domain/rules.ts';
import { fromBase64 } from './bytes.ts';
import { googleAccessToken } from './google_auth.ts';
import type { Fetch, ServiceAccount } from './google_auth.ts';

const SCOPE = 'https://www.googleapis.com/auth/androidpublisher';
/** The states in which the subscription's current period still counts (canceled: runs to the period's end). */
const RUNNING = new Set(['SUBSCRIPTION_STATE_ACTIVE', 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD', 'SUBSCRIPTION_STATE_CANCELED']);

interface SubscriptionPurchaseV2 {
  subscriptionState?: unknown;
  latestOrderId?: unknown;
  testPurchase?: unknown;
  lineItems?: { productId?: unknown; expiryTime?: unknown; latestSuccessfulOrderId?: unknown }[];
}

export class GooglePlayApi implements GooglePlayVerifier {
  private readonly config: { packageName: string; serviceAccount: ServiceAccount | null };
  private readonly fetchFn: Fetch;
  private readonly now: () => Date;

  constructor(
    config: { packageName: string; serviceAccount: ServiceAccount | null },
    fetchFn: Fetch = (input, init) => fetch(input, init),
    now: () => Date = () => new Date(),
  ) {
    this.config = config;
    this.fetchFn = fetchFn;
    this.now = now;
  }

  async subscription(purchaseToken: string): Promise<StoreVerdict<StoreTransaction>> {
    if (this.config.serviceAccount === null) return { ok: false, reason: 'unavailable' };
    let body: SubscriptionPurchaseV2;
    try {
      const accessToken = await googleAccessToken(this.config.serviceAccount, SCOPE, this.fetchFn, this.now());
      const response = await this.fetchFn(
        `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(this.config.packageName)}` +
          `/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`,
        { method: 'GET', headers: { Authorization: `Bearer ${accessToken}` }, signal: AbortSignal.timeout(10_000) },
      );
      // An unknown or forged token: 400 (invalid value), 404 or 410 (purchase gone).
      if (response.status === 400 || response.status === 404 || response.status === 410) return { ok: false, reason: 'invalid' };
      if (!response.ok) return { ok: false, reason: 'unavailable' };
      body = (await response.json()) as SubscriptionPurchaseV2;
    } catch {
      return { ok: false, reason: 'unavailable' };
    }
    const item = body.lineItems?.[0];
    const orderId = typeof body.latestOrderId === 'string' ? body.latestOrderId : item?.latestSuccessfulOrderId;
    const expiry = typeof item?.expiryTime === 'string' ? Date.parse(item.expiryTime) : NaN;
    if (typeof item?.productId !== 'string' || typeof orderId !== 'string' || !Number.isFinite(expiry)) {
      return { ok: false, reason: 'invalid' };
    }
    const state = typeof body.subscriptionState === 'string' ? body.subscriptionState : '';
    return {
      ok: true,
      value: {
        storeRef: purchaseToken,
        periodId: orderId,
        productId: item.productId,
        sandbox: body.testPurchase !== undefined && body.testPurchase !== null,
        periodEndDay: dayOf(new Date(expiry)),
        active: RUNNING.has(state) && expiry > this.now().getTime(),
        revoked: false,
      },
    };
  }
}

const GOOGLE_ISSUERS = new Set(['https://accounts.google.com', 'accounts.google.com']);
const GOOGLE_KEYS = 'https://www.googleapis.com/oauth2/v3/certs';

export interface PushConfig {
  /** The audience set on the Pub/Sub push subscription (PUBSUB_AUDIENCE); empty means not configured. */
  audience: string;
  /** The push subscription's service account e-mail (PUBSUB_SERVICE_ACCOUNT); empty: any Google-signed sender. */
  serviceAccountEmail: string;
}

/** Verifies the `Authorization: Bearer <OIDC token>` of a Pub/Sub push: Google's signature, issuer, audience, expiry. */
export class PubSubPushAuthenticator implements PushAuthenticator {
  private readonly config: PushConfig;
  private readonly fetchFn: Fetch;
  private readonly now: () => Date;

  constructor(config: PushConfig, fetchFn: Fetch = (input, init) => fetch(input, init), now: () => Date = () => new Date()) {
    this.config = config;
    this.fetchFn = fetchFn;
    this.now = now;
  }

  async verify(authorization: string | null): Promise<Verdict> {
    if (this.config.audience.trim() === '') return { ok: false, reason: 'unavailable' };
    const token = authorization?.match(/^Bearer\s+(\S+)\s*$/i)?.[1];
    if (token === undefined) return { ok: false, reason: 'invalid' };
    const parts = token.split('.');
    if (parts.length !== 3) return { ok: false, reason: 'invalid' };
    let header: { alg?: unknown; kid?: unknown };
    let claims: { iss?: unknown; aud?: unknown; exp?: unknown; iat?: unknown; email?: unknown; email_verified?: unknown };
    try {
      header = JSON.parse(new TextDecoder().decode(fromBase64(parts[0]!)));
      claims = JSON.parse(new TextDecoder().decode(fromBase64(parts[1]!)));
    } catch {
      return { ok: false, reason: 'invalid' };
    }
    if (header.alg !== 'RS256' || typeof header.kid !== 'string') return { ok: false, reason: 'invalid' };
    let jwk: JsonWebKey | undefined;
    try {
      const response = await this.fetchFn(GOOGLE_KEYS, { method: 'GET', signal: AbortSignal.timeout(10_000) });
      if (!response.ok) return { ok: false, reason: 'unavailable' };
      const keys = ((await response.json()) as { keys?: (JsonWebKey & { kid?: string })[] }).keys ?? [];
      jwk = keys.find((k) => k.kid === header.kid);
    } catch {
      return { ok: false, reason: 'unavailable' };
    }
    if (jwk === undefined) return { ok: false, reason: 'invalid' };
    try {
      const key = await crypto.subtle.importKey('jwk', { kty: jwk.kty, n: jwk.n, e: jwk.e }, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, [
        'verify',
      ]);
      const signed = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
      if (!(await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, fromBase64(parts[2]!), signed))) return { ok: false, reason: 'invalid' };
    } catch {
      return { ok: false, reason: 'invalid' };
    }
    const nowSeconds = this.now().getTime() / 1000;
    const ok =
      typeof claims.iss === 'string' &&
      GOOGLE_ISSUERS.has(claims.iss) &&
      claims.aud === this.config.audience &&
      typeof claims.exp === 'number' &&
      claims.exp > nowSeconds &&
      (typeof claims.iat !== 'number' || claims.iat <= nowSeconds + 300) &&
      (this.config.serviceAccountEmail === '' || (claims.email === this.config.serviceAccountEmail && claims.email_verified === true));
    return ok ? { ok: true } : { ok: false, reason: 'invalid' };
  }
}
