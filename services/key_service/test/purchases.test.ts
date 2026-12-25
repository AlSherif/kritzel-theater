// SPDX-License-Identifier: AGPL-3.0-or-later
// Plan subscription's acceptance cases through the HTTP routes, on the test D1 database, with OpenRouter and the
// stores faked: a verified purchase raises the key to usage + allowance once, a renewal lets the rest lapse, a refund,
// revoke or expiry limits the key to its usage, forgeries change nothing, sandbox purchases grant only the token
// amount, and everything answers 404 while purchases are off.
import { env } from 'cloudflare:workers';
import { describe, expect, it } from 'vitest';
import type { StoreTransaction } from '../src/ports.ts';
import { ANDROID_PACKAGE, addInvite, harness, post } from './support/fakes.ts';
import type { Harness } from './support/fakes.ts';

const PRODUCT = 'kritzel_ai_monthly';

function transaction(over: Partial<StoreTransaction> = {}): StoreTransaction {
  return {
    storeRef: '2000000123456789',
    periodId: '2000000123456789',
    productId: PRODUCT,
    sandbox: false,
    periodEndDay: '2027-02-15',
    active: true,
    revoked: false,
    ...over,
  };
}

/** A registered install (invite, one-off 0.05 so the subscription's change is visible) with usage on its key. */
async function install(h: Harness, installId: string, usage = 0.02): Promise<string> {
  await addInvite(`SUB-${installId.slice(-4)}`, { allowanceUsd: 0.05, monthly: false });
  const response = await post(h.app, '/v1/installs', {
    installId,
    platform: 'ios',
    attestation: { kind: 'none' },
    inviteCode: `SUB-${installId.slice(-4)}`,
  });
  expect(response.status).toBe(201);
  const { installSecret } = (await response.json()) as { installSecret: string };
  const hash = [...h.openRouter.keys.keys()].at(-1)!;
  h.openRouter.keys.get(hash)!.usage = usage;
  return installSecret;
}

function keyOf(h: Harness): { limit: number | null; limit_reset: string | null; usage: number } {
  return [...h.openRouter.keys.values()].at(-1)!;
}

async function buy(h: Harness, installId: string, secret: string, signedTransaction = 'jws-first'): Promise<Response> {
  return post(h.app, '/v1/purchases', { installId, store: 'appStore', signedTransaction }, secret);
}

async function appleNotice(h: Harness, signedPayload: string): Promise<Response> {
  return post(h.app, '/v1/notifications/apple', { signedPayload });
}

async function ledger(): Promise<{ kind: string; amount_usd: number }[]> {
  return (await env.DB.prepare('SELECT kind, amount_usd FROM ledger ORDER BY rowid').all<{ kind: string; amount_usd: number }>()).results;
}

describe('POST /v1/purchases', () => {
  it('raises the key to usage + allowance for a verified first purchase, without a monthly reset', async () => {
    const h = harness();
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0001';
    const secret = await install(h, id);
    h.appStore.transactions.set('jws-first', transaction());
    const response = await buy(h, id, secret);
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({
      allowance: { kind: 'subscription', limitUsd: 1.08, resets: 'period', periodEnd: '2027-02-15' },
    });
    expect(keyOf(h)).toMatchObject({ limit: 1.1, limit_reset: null });
    expect(await ledger()).toEqual([{ kind: 'purchase', amount_usd: 1.08 }]);
    const row = await env.DB.prepare('SELECT allowance_kind, version FROM installs').first();
    expect(row).toEqual({ allowance_kind: 'subscription', version: 1 });
    const subscription = await env.DB.prepare('SELECT * FROM subscriptions').first<Record<string, unknown>>();
    expect(subscription).toMatchObject({ store: 'appStore', product: PRODUCT, sandbox: 0, state: 'active', period_end_day: '2027-02-15', allowance_usd: 1.08 });
    // Only hashes: no store id in D1.
    expect(JSON.stringify(subscription)).not.toContain('2000000123456789');
  });

  it('is idempotent: the same transaction again raises nothing', async () => {
    const h = harness();
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0002';
    const secret = await install(h, id);
    h.appStore.transactions.set('jws-first', transaction());
    await buy(h, id, secret);
    keyOf(h).usage = 0.5;
    const again = await buy(h, id, secret);
    expect(again.status).toBe(200);
    expect(((await again.json()) as { allowance: { kind: string } }).allowance.kind).toBe('subscription');
    expect(keyOf(h).limit).toBe(1.1);
    expect(h.openRouter.count('PATCH', /^\/keys\//)).toBe(1);
    expect(await ledger()).toHaveLength(1);
  });

  it('answers 400 for a forged transaction and changes nothing', async () => {
    const h = harness();
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0003';
    const secret = await install(h, id);
    const response = await buy(h, id, secret, 'forged.jws.value');
    expect(response.status).toBe(400);
    expect(await response.json()).toEqual({ error: 'purchase_invalid' });
    const forgedToken = await post(h.app, '/v1/purchases', { installId: id, store: 'googlePlay', purchaseToken: 'forged-token' }, secret);
    expect(forgedToken.status).toBe(400);
    expect(keyOf(h).limit).toBe(0.05);
    expect(h.openRouter.count('PATCH', /^\/keys\//)).toBe(0);
    expect(await ledger()).toEqual([]);
    expect(await env.DB.prepare('SELECT COUNT(*) AS n FROM subscriptions').first()).toEqual({ n: 0 });
  });

  it('grants only the sandbox allowance for a sandbox purchase', async () => {
    const h = harness();
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0004';
    const secret = await install(h, id);
    h.appStore.transactions.set('jws-first', transaction({ sandbox: true }));
    const response = await buy(h, id, secret);
    expect(((await response.json()) as { allowance: { limitUsd: number } }).allowance.limitUsd).toBe(0.01);
    expect(keyOf(h).limit).toBe(0.03);
    expect(await ledger()).toEqual([{ kind: 'purchase', amount_usd: 0.01 }]);
  });

  it('takes only sandbox purchases in sandbox mode, and only the configured product', async () => {
    const h = harness({}, { mode: 'sandbox' });
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0005';
    const secret = await install(h, id);
    h.appStore.transactions.set('jws-real', transaction());
    h.appStore.transactions.set('jws-other', transaction({ sandbox: true, productId: 'something_else' }));
    for (const jws of ['jws-real', 'jws-other']) {
      const response = await buy(h, id, secret, jws);
      expect(response.status).toBe(403);
      expect(await response.json()).toEqual({ error: 'purchase_not_accepted' });
    }
    expect(keyOf(h).limit).toBe(0.05);
  });

  it('answers 410 for an expired or revoked subscription, 401 without the secret and 503 when the store is unreachable', async () => {
    const h = harness();
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0006';
    const secret = await install(h, id);
    h.appStore.transactions.set('jws-old', transaction({ active: false }));
    expect((await buy(h, id, secret, 'jws-old')).status).toBe(410);
    h.appStore.transactions.set('jws-first', transaction());
    expect((await buy(h, id, 'wrong-secret')).status).toBe(401);
    h.appStore.unavailable = true;
    expect((await buy(h, id, secret)).status).toBe(503);
    expect(keyOf(h).limit).toBe(0.05);
  });

  it('confirms a Google Play purchase from its token', async () => {
    const h = harness();
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0007';
    const secret = await install(h, id, 0);
    h.googlePlay.subscriptions.set('play-token-1', transaction({ storeRef: 'play-token-1', periodId: 'GPA.3345-1234-5678-90123' }));
    const response = await post(h.app, '/v1/purchases', { installId: id, store: 'googlePlay', purchaseToken: 'play-token-1' }, secret);
    expect(response.status).toBe(200);
    expect(keyOf(h).limit).toBe(1.08);
  });

  it('answers 400 when the store\'s field is missing', async () => {
    const h = harness();
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0008';
    const secret = await install(h, id);
    expect((await post(h.app, '/v1/purchases', { installId: id, store: 'appStore', purchaseToken: 'x' }, secret)).status).toBe(400);
  });

  it('moves what is left of the period to another install on a restore', async () => {
    const h = harness();
    const first = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0009';
    const second = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0010';
    const firstSecret = await install(h, first, 0);
    h.appStore.transactions.set('jws-first', transaction());
    await buy(h, first, firstSecret);
    const firstKey = [...h.openRouter.keys.values()].at(-1)!;
    firstKey.usage = 0.3; // 0.78 left of 1.08
    const secondSecret = await install(h, second, 0.01);
    const restored = await buy(h, second, secondSecret);
    expect(restored.status).toBe(200);
    expect(firstKey.limit).toBe(0.3);
    expect(keyOf(h).limit).toBe(0.79);
    expect((await ledger()).map((r) => r.kind)).toEqual(['purchase', 'transfer']);
    const subscription = await env.DB.prepare('SELECT install_hash FROM subscriptions').first<{ install_hash: string }>();
    const secondHash = await h.secrets.hash('install', second);
    expect(subscription!.install_hash).toBe(secondHash);
    // The same restore again moves nothing.
    keyOf(h).usage = 0.2;
    await buy(h, second, secondSecret);
    expect(keyOf(h).limit).toBe(0.79);
  });

  it('moves a disconnected install\'s held rest once: the old install forgets it', async () => {
    const h = harness();
    const first = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0012';
    const second = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0013';
    const firstSecret = await install(h, first, 0);
    h.appStore.transactions.set('jws-first', transaction());
    await buy(h, first, firstSecret);
    keyOf(h).usage = 0.38; // 0.70 left
    await h.app.request(`/v1/installs/${first}/key`, { method: 'DELETE', headers: { Authorization: `Bearer ${firstSecret}` } });
    const firstHash = await h.secrets.hash('install', first);
    expect(await env.DB.prepare('SELECT held_usd FROM installs WHERE install_hash = ?').bind(firstHash).first()).toEqual({ held_usd: 0.7 });
    const secondSecret = await install(h, second, 0);
    expect((await buy(h, second, secondSecret)).status).toBe(200);
    expect(keyOf(h).limit).toBe(0.7);
    expect(await env.DB.prepare('SELECT held_usd, held_until_day FROM installs WHERE install_hash = ?').bind(firstHash).first()).toEqual({
      held_usd: null,
      held_until_day: null,
    });
  });

  it('moves the same rest again when the first move\'s write was lost (the old key is capped only after the save)', async () => {
    const h = harness();
    const first = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0014';
    const second = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0015';
    const firstSecret = await install(h, first, 0);
    h.appStore.transactions.set('jws-first', transaction());
    await buy(h, first, firstSecret);
    const firstKey = keyOf(h);
    firstKey.usage = 0.3; // 0.78 left
    const secondSecret = await install(h, second, 0);
    const savePeriod = h.deps.store.savePeriod.bind(h.deps.store);
    let lose = true;
    h.deps.store.savePeriod = async (entry) => {
      if (lose) {
        lose = false;
        return false; // a concurrent change of the install won
      }
      return savePeriod(entry);
    };
    expect((await buy(h, second, secondSecret)).status).toBe(409);
    expect(firstKey.limit).toBe(1.08);
    expect((await buy(h, second, secondSecret)).status).toBe(200);
    expect(keyOf(h).limit).toBe(0.78);
    expect(firstKey.limit).toBe(0.3);
  });

  it('answers 404 on every purchase route while purchases are off', async () => {
    const h = harness({}, { mode: 'off' });
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0011';
    const secret = await install(h, id);
    h.appStore.transactions.set('jws-first', transaction());
    expect((await buy(h, id, secret)).status).toBe(404);
    expect((await appleNotice(h, 'anything')).status).toBe(404);
    const google = await h.app.request('/v1/notifications/google', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: h.push.accepted },
      body: JSON.stringify({ message: { data: 'e30=' } }),
    });
    expect(google.status).toBe(404);
    expect(keyOf(h).limit).toBe(0.05);
  });
});

describe('POST /v1/notifications/apple', () => {
  async function subscribed(h: Harness, id: string): Promise<void> {
    const secret = await install(h, id, 0);
    h.appStore.transactions.set('jws-first', transaction());
    expect((await buy(h, id, secret)).status).toBe(200);
  }

  it('sets the limit to usage + allowance on a renewal (the rest lapses), once per period', async () => {
    const h = harness();
    await subscribed(h, '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0101');
    keyOf(h).usage = 0.4; // 0.68 left, which lapses
    h.appStore.notifications.set('renew-1', {
      type: 'DID_RENEW',
      subtype: null,
      sandbox: false,
      transaction: transaction({ periodId: '2000000999000001', periodEndDay: '2027-03-15' }),
    });
    expect((await appleNotice(h, 'renew-1')).status).toBe(200);
    expect(keyOf(h).limit).toBe(1.48);
    expect((await appleNotice(h, 'renew-1')).status).toBe(200);
    expect(keyOf(h).limit).toBe(1.48);
    expect((await ledger()).map((r) => r.kind)).toEqual(['purchase', 'renewal']);
    expect(await env.DB.prepare('SELECT period_end_day FROM subscriptions').first()).toEqual({ period_end_day: '2027-03-15' });
  });

  for (const [type, kind] of [
    ['REFUND', 'refund'],
    ['REVOKE', 'revoke'],
    ['EXPIRED', 'expire'],
  ] as const) {
    it(`limits the key to its usage on ${type}`, async () => {
      const h = harness();
      await subscribed(h, `6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c02${type.length.toString().padStart(2, '0')}`);
      keyOf(h).usage = 0.25;
      h.appStore.notifications.set('end', { type, subtype: null, sandbox: false, transaction: transaction({ active: false, revoked: type !== 'EXPIRED' }) });
      expect((await appleNotice(h, 'end')).status).toBe(200);
      expect(keyOf(h).limit).toBe(0.25);
      expect((await ledger()).map((r) => r.kind)).toEqual(['purchase', kind]);
      expect(await env.DB.prepare('SELECT state FROM subscriptions').first()).toEqual({ state: 'ended' });
    });
  }

  it('only records a refund of an earlier period; the running one stays', async () => {
    const h = harness();
    await subscribed(h, '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0106');
    keyOf(h).usage = 0.25;
    h.appStore.notifications.set('old-refund', {
      type: 'REFUND',
      subtype: null,
      sandbox: false,
      transaction: transaction({ periodId: '2000000000000001', periodEndDay: '2027-01-15', active: false, revoked: true }),
    });
    expect((await appleNotice(h, 'old-refund')).status).toBe(200);
    expect(keyOf(h).limit).toBe(1.08);
    expect(await env.DB.prepare('SELECT state FROM subscriptions').first()).toEqual({ state: 'active' });
    expect((await ledger()).map((r) => r.kind)).toEqual(['purchase', 'refund']);
  });

  it('falls back to the install\'s monthly invite when the subscription ends', async () => {
    const h = harness();
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0107';
    await addInvite('SUB-MONTHLY', { allowanceUsd: 1 });
    const response = await post(h.app, '/v1/installs', { installId: id, platform: 'ios', attestation: { kind: 'none' }, inviteCode: 'SUB-MONTHLY' });
    const { installSecret } = (await response.json()) as { installSecret: string };
    h.appStore.transactions.set('jws-first', transaction());
    expect((await buy(h, id, installSecret)).status).toBe(200);
    keyOf(h).usage = 0.3;
    h.appStore.notifications.set('end', { type: 'EXPIRED', subtype: null, sandbox: false, transaction: transaction({ active: false }) });
    expect((await appleNotice(h, 'end')).status).toBe(200);
    expect(keyOf(h)).toMatchObject({ limit: 1, limit_reset: 'monthly' });
    expect(await env.DB.prepare('SELECT allowance_kind FROM installs').first()).toEqual({ allowance_kind: 'invite' });
  });

  it('answers 400 for a forged payload and changes nothing', async () => {
    const h = harness();
    await subscribed(h, '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0103');
    const response = await appleNotice(h, 'forged');
    expect(response.status).toBe(400);
    expect(keyOf(h).limit).toBe(1.08);
    expect(await ledger()).toHaveLength(1);
  });

  it('acknowledges and ignores a subscription it never saw confirmed, and other types', async () => {
    const h = harness();
    await subscribed(h, '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0104');
    h.appStore.notifications.set('stranger', { type: 'DID_RENEW', subtype: null, sandbox: false, transaction: transaction({ storeRef: 'other', periodId: 'x1' }) });
    h.appStore.notifications.set('status', { type: 'DID_CHANGE_RENEWAL_STATUS', subtype: 'AUTO_RENEW_DISABLED', sandbox: false, transaction: transaction() });
    expect((await appleNotice(h, 'stranger')).status).toBe(200);
    expect((await appleNotice(h, 'status')).status).toBe(200);
    expect(await ledger()).toHaveLength(1);
  });

  it('holds a renewal\'s allowance for a key-less install', async () => {
    const h = harness();
    const id = '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0105';
    const secret = await install(h, id, 0);
    h.appStore.transactions.set('jws-first', transaction());
    await buy(h, id, secret);
    const removed = await h.app.request(`/v1/installs/${id}/key`, { method: 'DELETE', headers: { Authorization: `Bearer ${secret}` } });
    expect(removed.status).toBe(200);
    h.appStore.notifications.set('renew', { type: 'DID_RENEW', subtype: null, sandbox: false, transaction: transaction({ periodId: 'p2', periodEndDay: '2027-03-15' }) });
    expect((await appleNotice(h, 'renew')).status).toBe(200);
    expect(await env.DB.prepare('SELECT openrouter_key_hash, held_usd, held_until_day FROM installs').first()).toEqual({
      openrouter_key_hash: null,
      held_usd: 1.08,
      held_until_day: '2027-03-15',
    });
  });
});

describe('POST /v1/notifications/google', () => {
  async function push(h: Harness, notification: unknown, auth = h.push.accepted): Promise<Response> {
    return h.app.request('/v1/notifications/google', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: auth },
      body: JSON.stringify({ message: { data: btoa(JSON.stringify(notification)), messageId: '1' }, subscription: 'projects/p/subscriptions/s' }),
    });
  }

  async function subscribed(h: Harness, id: string): Promise<void> {
    const secret = await install(h, id, 0);
    h.googlePlay.subscriptions.set('tok', transaction({ storeRef: 'tok', periodId: 'GPA.1-0' }));
    expect((await post(h.app, '/v1/purchases', { installId: id, store: 'googlePlay', purchaseToken: 'tok' }, secret)).status).toBe(200);
  }

  it('answers 401 without a valid OIDC token and changes nothing', async () => {
    const h = harness();
    await subscribed(h, '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0201');
    const response = await push(h, { packageName: ANDROID_PACKAGE, subscriptionNotification: { notificationType: 12, purchaseToken: 'tok' } }, 'Bearer forged');
    expect(response.status).toBe(401);
    expect(keyOf(h).limit).toBe(1.08);
  });

  it('renews from the subscription state the Play Developer API reports', async () => {
    const h = harness();
    await subscribed(h, '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0202');
    keyOf(h).usage = 1;
    h.googlePlay.subscriptions.set('tok', transaction({ storeRef: 'tok', periodId: 'GPA.1-0..0', periodEndDay: '2027-03-15' }));
    const response = await push(h, { packageName: ANDROID_PACKAGE, subscriptionNotification: { notificationType: 2, purchaseToken: 'tok', subscriptionId: PRODUCT } });
    expect(response.status).toBe(200);
    expect(keyOf(h).limit).toBe(2.08);
    expect((await ledger()).map((r) => r.kind)).toEqual(['purchase', 'renewal']);
  });

  it('limits the key to its usage on a revoke, an expiry and a voided purchase', async () => {
    for (const [index, notification, kind] of [
      [1, { subscriptionNotification: { notificationType: 12, purchaseToken: 'tok' } }, 'revoke'],
      [2, { subscriptionNotification: { notificationType: 13, purchaseToken: 'tok' } }, 'expire'],
      [3, { voidedPurchaseNotification: { purchaseToken: 'tok', orderId: 'GPA.1-0', productType: 1 } }, 'refund'],
    ] as const) {
      await env.DB.batch(['invite_uses', 'subscriptions', 'installs', 'invites', 'ledger', 'new_keys'].map((t) => env.DB.prepare(`DELETE FROM ${t}`)));
      const h = harness();
      await subscribed(h, `6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c030${index}`);
      keyOf(h).usage = 0.5;
      h.googlePlay.subscriptions.set('tok', transaction({ storeRef: 'tok', periodId: 'GPA.1-0', active: false, revoked: kind !== 'expire' }));
      expect((await push(h, { packageName: ANDROID_PACKAGE, ...notification })).status).toBe(200);
      expect(keyOf(h).limit).toBe(0.5);
      expect((await ledger()).map((r) => r.kind)).toEqual(['purchase', kind]);
    }
  });

  it('leaves the running period alone when an earlier order is refunded and the subscription runs on', async () => {
    const h = harness();
    await subscribed(h, '6a1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0310');
    keyOf(h).usage = 0.5;
    const response = await push(h, { packageName: ANDROID_PACKAGE, voidedPurchaseNotification: { purchaseToken: 'tok', orderId: 'GPA.1-0..0', productType: 1 } });
    expect(response.status).toBe(200);
    expect(keyOf(h).limit).toBe(1.08);
    expect((await ledger()).map((r) => r.kind)).toEqual(['purchase', 'refund']);
    expect(await env.DB.prepare('SELECT state FROM subscriptions').first()).toEqual({ state: 'active' });
  });

  it('acknowledges a test notification and another package', async () => {
    const h = harness();
    expect((await push(h, { packageName: ANDROID_PACKAGE, testNotification: { version: '1.0' } })).status).toBe(200);
    expect((await push(h, { packageName: 'other.app', subscriptionNotification: { notificationType: 2, purchaseToken: 'tok' } })).status).toBe(200);
    expect(await ledger()).toEqual([]);
  });
});
