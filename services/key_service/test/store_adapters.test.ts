// SPDX-License-Identifier: AGPL-3.0-or-later
// The store adapters against payloads signed by test chains (test/support/store_signing.ts) and fake fetches: Apple's
// JWS chain and signature, Google's subscriptionsv2 shape, the Pub/Sub push's OIDC token. No call leaves the machine.
import { describe, expect, it } from 'vitest';
import { AppleStoreVerifier } from '../src/adapters/apple_store.ts';
import { GooglePlayApi, PubSubPushAuthenticator } from '../src/adapters/google_play.ts';
import { SIGNED_AT, appleChain, appleTransaction, googleSigner } from './support/store_signing.ts';
import { generateServiceAccount } from './support/google_account.ts';

const BUNDLE = 'app.example.test';

describe('AppleStoreVerifier', () => {
  it('reads a signed subscription transaction', async () => {
    const chain = await appleChain();
    const verifier = new AppleStoreVerifier({ bundleId: BUNDLE, rootPem: chain.rootPem }, () => SIGNED_AT);
    expect(await verifier.transaction(await chain.sign(appleTransaction()))).toEqual({
      ok: true,
      value: {
        storeRef: '2000000800000001',
        periodId: '2000000812345678',
        productId: 'kritzel_ai_monthly',
        sandbox: false,
        periodEndDay: '2027-02-14',
        active: true,
        revoked: false,
      },
    });
    const sandbox = await verifier.transaction(await chain.sign(appleTransaction({ environment: 'Sandbox', revocationDate: SIGNED_AT.getTime() })));
    expect(sandbox.ok && sandbox.value).toMatchObject({ sandbox: true, active: false, revoked: true });
  });

  it('refuses a forged signature, a foreign chain, a missing marker, another bundle and a one-time product', async () => {
    const chain = await appleChain();
    const verifier = new AppleStoreVerifier({ bundleId: BUNDLE, rootPem: chain.rootPem }, () => SIGNED_AT);
    const good = await chain.sign(appleTransaction());
    const [header, , signature] = good.split('.');
    const tampered = `${header}.${btoa(JSON.stringify(appleTransaction({ productId: 'other' }))).replace(/=+$/, '')}.${signature}`;
    for (const jws of [
      tampered,
      await chain.sign(appleTransaction(), { stranger: true }),
      await chain.sign(appleTransaction(), { leafMarker: false }),
      await chain.sign(appleTransaction({ bundleId: 'other.app' })),
      await chain.sign(appleTransaction({ type: 'Consumable' })),
      'not-a-jws',
    ]) {
      expect(await verifier.transaction(jws)).toEqual({ ok: false, reason: 'invalid' });
    }
    // Certificates outside their validity.
    const later = new AppleStoreVerifier({ bundleId: BUNDLE, rootPem: chain.rootPem }, () => new Date('2031-01-01T00:00:00Z'));
    expect(await later.transaction(good)).toEqual({ ok: false, reason: 'invalid' });
  });

  it('is unavailable without Apple\'s root', async () => {
    const chain = await appleChain();
    const verifier = new AppleStoreVerifier({ bundleId: BUNDLE, rootPem: '' }, () => SIGNED_AT);
    expect(await verifier.transaction(await chain.sign(appleTransaction()))).toEqual({ ok: false, reason: 'unavailable' });
  });

  it('reads a V2 notification and the transaction inside it', async () => {
    const chain = await appleChain();
    const verifier = new AppleStoreVerifier({ bundleId: BUNDLE, rootPem: chain.rootPem }, () => SIGNED_AT);
    const payload = {
      notificationType: 'DID_RENEW',
      notificationUUID: '002e14d5-51f5-4503-b5a8-c3a1af68eb20',
      data: {
        appAppleId: 1234567890,
        bundleId: BUNDLE,
        bundleVersion: '1',
        environment: 'Sandbox',
        signedTransactionInfo: await chain.sign(appleTransaction({ environment: 'Sandbox' })),
        signedRenewalInfo: await chain.sign({ autoRenewStatus: 1 }),
        status: 1,
      },
      version: '2.0',
      signedDate: SIGNED_AT.getTime(),
    };
    const verdict = await verifier.notification(await chain.sign(payload));
    expect(verdict.ok && verdict.value).toMatchObject({ type: 'DID_RENEW', subtype: null, sandbox: true, transaction: { periodId: '2000000812345678' } });
    expect(await verifier.notification(await chain.sign({ ...payload, data: { ...payload.data, bundleId: 'x' } }))).toEqual({ ok: false, reason: 'invalid' });
  });
});

describe('GooglePlayApi', () => {
  it('reads subscriptionsv2 with a service account token', async () => {
    const account = await generateServiceAccount();
    const seen: string[] = [];
    const fetchFn = async (url: string) => {
      seen.push(url);
      if (url.startsWith('https://oauth2.googleapis.com/token')) return Response.json({ access_token: 'ya29.test' });
      return Response.json({
        kind: 'androidpublisher#subscriptionPurchaseV2',
        startTime: '2027-01-14T10:00:00Z',
        regionCode: 'DE',
        subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
        latestOrderId: 'GPA.3345-1234-5678-90123',
        acknowledgementState: 'ACKNOWLEDGEMENT_STATE_PENDING',
        testPurchase: {},
        lineItems: [{ productId: 'kritzel_ai_monthly', expiryTime: '2027-02-14T10:00:00Z', autoRenewingPlan: { autoRenewEnabled: true } }],
      });
    };
    const api = new GooglePlayApi({ packageName: 'app.example', serviceAccount: account }, fetchFn, () => SIGNED_AT);
    expect(await api.subscription('token/with+chars')).toEqual({
      ok: true,
      value: {
        storeRef: 'token/with+chars',
        periodId: 'GPA.3345-1234-5678-90123',
        productId: 'kritzel_ai_monthly',
        sandbox: true,
        periodEndDay: '2027-02-14',
        active: true,
        revoked: false,
      },
    });
    expect(seen[1]).toBe(
      'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/app.example/purchases/subscriptionsv2/tokens/token%2Fwith%2Bchars',
    );
  });

  it('calls a token Google doesn\'t know invalid, a server error unavailable, and is unavailable unconfigured', async () => {
    const account = await generateServiceAccount();
    const answering = (status: number) => async (url: string) =>
      url.startsWith('https://oauth2') ? Response.json({ access_token: 't' }) : Response.json({ error: {} }, { status });
    expect(await new GooglePlayApi({ packageName: 'p', serviceAccount: account }, answering(400), () => SIGNED_AT).subscription('x')).toEqual({ ok: false, reason: 'invalid' });
    expect(await new GooglePlayApi({ packageName: 'p', serviceAccount: account }, answering(410), () => SIGNED_AT).subscription('x')).toEqual({ ok: false, reason: 'invalid' });
    expect(await new GooglePlayApi({ packageName: 'p', serviceAccount: account }, answering(500), () => SIGNED_AT).subscription('x')).toEqual({ ok: false, reason: 'unavailable' });
    expect(await new GooglePlayApi({ packageName: 'p', serviceAccount: null }).subscription('x')).toEqual({ ok: false, reason: 'unavailable' });
  });
});

describe('PubSubPushAuthenticator', () => {
  const claims = (over: Record<string, unknown> = {}) => ({
    iss: 'https://accounts.google.com',
    aud: 'https://keys.example.test/v1/notifications/google',
    email: 'pubsub-push@project.iam.gserviceaccount.com',
    email_verified: true,
    iat: SIGNED_AT.getTime() / 1000 - 10,
    exp: SIGNED_AT.getTime() / 1000 + 3590,
    ...over,
  });

  it('accepts Google\'s token for this audience and sender, and refuses everything else', async () => {
    const signer = await googleSigner();
    const fetchFn = async () => Response.json(signer.jwks);
    const auth = new PubSubPushAuthenticator(
      { audience: 'https://keys.example.test/v1/notifications/google', serviceAccountEmail: 'pubsub-push@project.iam.gserviceaccount.com' },
      fetchFn,
      () => SIGNED_AT,
    );
    expect(await auth.verify(`Bearer ${await signer.token(claims())}`)).toEqual({ ok: true });
    const other = await googleSigner();
    for (const header of [
      null,
      'Bearer not.a.token',
      `Bearer ${await signer.token(claims({ aud: 'https://elsewhere' }))}`,
      `Bearer ${await signer.token(claims({ iss: 'https://evil.example' }))}`,
      `Bearer ${await signer.token(claims({ exp: SIGNED_AT.getTime() / 1000 - 1 }))}`,
      `Bearer ${await signer.token(claims({ email: 'someone@else.com' }))}`,
      `Bearer ${await signer.token(claims(), 'unknown-kid')}`,
      `Bearer ${await other.token(claims())}`,
    ]) {
      expect(await auth.verify(header)).toEqual({ ok: false, reason: 'invalid' });
    }
  });

  it('is unavailable without an audience or Google\'s keys', async () => {
    const signer = await googleSigner();
    expect(await new PubSubPushAuthenticator({ audience: '', serviceAccountEmail: '' }).verify('Bearer x')).toEqual({ ok: false, reason: 'unavailable' });
    const down = new PubSubPushAuthenticator({ audience: 'a', serviceAccountEmail: '' }, async () => new Response('', { status: 503 }), () => SIGNED_AT);
    expect(await down.verify(`Bearer ${await signer.token(claims({ aud: 'a' }))}`)).toEqual({ ok: false, reason: 'unavailable' });
  });
});
