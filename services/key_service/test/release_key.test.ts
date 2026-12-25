// SPDX-License-Identifier: AGPL-3.0-or-later
// The owner's decisions of 2026-12-25 through the routes and the clean-up, with OpenRouter faked: "Disconnect" deletes
// the key and holds what was left, a reconnect with the install secret gets a key limited to it (full again in the
// next period), the clean-up deletes keys whose usage stayed the same for two months, and the starter can be switched
// off for the invite-only beta.
import { env } from 'cloudflare:workers';
import { describe, expect, it } from 'vitest';
import { cleanUpUnusedKeys, refillHeldKeys } from '../src/domain/release_key_use_case.ts';
import type { StoreTransaction } from '../src/ports.ts';
import { addInvite, harness, post } from './support/fakes.ts';
import type { Harness } from './support/fakes.ts';

async function register(h: Harness, installId: string, code: string): Promise<string> {
  const response = await post(h.app, '/v1/installs', { installId, platform: 'android', attestation: { kind: 'none' }, inviteCode: code });
  expect(response.status).toBe(201);
  return ((await response.json()) as { installSecret: string }).installSecret;
}

async function disconnect(h: Harness, installId: string, secret?: string): Promise<Response> {
  return h.app.request(`/v1/installs/${installId}/key`, {
    method: 'DELETE',
    headers: secret === undefined ? {} : { Authorization: `Bearer ${secret}` },
  });
}

async function installRow(): Promise<Record<string, unknown>> {
  return (await env.DB.prepare('SELECT openrouter_key_hash, held_usd, held_until_day, usage_mark, usage_mark_day FROM installs').first())!;
}

const subscription = (over: Partial<StoreTransaction> = {}): StoreTransaction => ({
  storeRef: 'orig-1',
  periodId: 'txn-1',
  productId: 'kritzel_ai_monthly',
  sandbox: false,
  periodEndDay: '2027-02-15',
  active: true,
  revoked: false,
  ...over,
});

describe('DELETE /v1/installs/{installId}/key', () => {
  it('deletes the key, holds what is left of a monthly invite until the month\'s end, and gives it back on a reconnect', async () => {
    const h = harness();
    await addInvite('DEL-0001', { allowanceUsd: 1 });
    const id = '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0001';
    const secret = await register(h, id, 'DEL-0001');
    h.openRouter.keys.get('hash1')!.usage = 0.4;
    const response = await disconnect(h, id, secret);
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ deleted: true });
    expect(h.openRouter.keys.size).toBe(0);
    expect(await installRow()).toMatchObject({ openrouter_key_hash: null, held_usd: 0.6, held_until_day: '2027-01-31' });

    // Reconnect in the same month: a key with what was held, refilled after the month (its refill day); the reconnect
    // counts on the rotation counter.
    const again = await post(h.app, '/v1/installs', { installId: id, platform: 'android', attestation: { kind: 'none' } }, secret);
    expect(again.status).toBe(201);
    expect(h.openRouter.keys.get('hash2')).toMatchObject({ limit: 0.6, limit_reset: 'monthly' });
    expect(await installRow()).toMatchObject({ openrouter_key_hash: 'hash2', held_usd: null, held_until_day: '2027-01-31', usage_mark: 0 });
    expect(await env.DB.prepare('SELECT rotations FROM installs').first()).toEqual({ rotations: 1 });
    // A second disconnect and reconnect in the same month: still only what is left, never refilled.
    h.openRouter.keys.get('hash2')!.usage = 0.1;
    await disconnect(h, id, secret);
    await post(h.app, '/v1/installs', { installId: id, platform: 'android', attestation: { kind: 'none' } }, secret);
    expect(h.openRouter.keys.get('hash3')).toMatchObject({ limit: 0.5 });
  });

  it('gives a reconnected monthly key its full limit back once the held month is over (the daily job)', async () => {
    const h = harness();
    await addInvite('DEL-0010', { allowanceUsd: 1 });
    const id = '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0010';
    const secret = await register(h, id, 'DEL-0010');
    h.openRouter.keys.get('hash1')!.usage = 0.9;
    await disconnect(h, id, secret);
    await post(h.app, '/v1/installs', { installId: id, platform: 'android', attestation: { kind: 'none' } }, secret);
    expect(h.openRouter.keys.get('hash2')).toMatchObject({ limit: 0.1 });
    // Still January: nothing to refill.
    expect(await refillHeldKeys(h.deps, 20)).toEqual({ refilled: 0, failed: 0 });
    h.clock.current = new Date('2027-02-01T03:17:00Z');
    expect(await refillHeldKeys(h.deps, 20)).toEqual({ refilled: 1, failed: 0 });
    expect(h.openRouter.keys.get('hash2')).toMatchObject({ limit: 1, limit_reset: 'monthly' });
    expect(await installRow()).toMatchObject({ openrouter_key_hash: 'hash2', held_until_day: null });
    expect(await refillHeldKeys(h.deps, 20)).toEqual({ refilled: 0, failed: 0 });
  });

  it('caps reconnects a month, so a Disconnect loop can\'t use up the daily cap of new keys', async () => {
    const h = harness();
    await addInvite('DEL-0011', { allowanceUsd: 1 });
    const id = '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0011';
    const secret = await register(h, id, 'DEL-0011');
    const statuses: number[] = [];
    for (let i = 0; i < 6; i++) {
      await disconnect(h, id, secret);
      statuses.push((await post(h.app, '/v1/installs', { installId: id, platform: 'android', attestation: { kind: 'none' } }, secret)).status);
    }
    // One rotation a month plus three reconnects.
    expect(statuses).toEqual([201, 201, 201, 201, 429, 429]);
  });

  it('gives a monthly invite its full allowance after the held month', async () => {
    const h = harness();
    await addInvite('DEL-0002', { allowanceUsd: 1 });
    const id = '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0002';
    const secret = await register(h, id, 'DEL-0002');
    h.openRouter.keys.get('hash1')!.usage = 0.9;
    await disconnect(h, id, secret);
    h.clock.current = new Date('2027-02-03T10:00:00Z');
    await post(h.app, '/v1/installs', { installId: id, platform: 'android', attestation: { kind: 'none' } }, secret);
    expect(h.openRouter.keys.get('hash2')).toMatchObject({ limit: 1 });
  });

  it('holds a subscription\'s rest until the period\'s end, and the next period is full again', async () => {
    const h = harness();
    await addInvite('DEL-0003', { allowanceUsd: 0.05, monthly: false });
    const id = '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0003';
    const secret = await register(h, id, 'DEL-0003');
    h.appStore.transactions.set('jws', subscription());
    expect((await post(h.app, '/v1/purchases', { installId: id, store: 'appStore', signedTransaction: 'jws' }, secret)).status).toBe(200);
    h.openRouter.keys.get('hash1')!.usage = 0.38; // limit 1.08, 0.70 left
    expect((await disconnect(h, id, secret)).status).toBe(200);
    expect(await installRow()).toMatchObject({ openrouter_key_hash: null, held_usd: 0.7, held_until_day: '2027-02-15' });

    const again = await post(h.app, '/v1/installs', { installId: id, platform: 'android', attestation: { kind: 'none' } }, secret);
    expect(again.status).toBe(201);
    expect(((await again.json()) as { allowance: unknown }).allowance).toEqual({
      kind: 'subscription',
      limitUsd: 1.08,
      resets: 'period',
      periodEnd: '2027-02-15',
    });
    expect(h.openRouter.keys.get('hash2')).toMatchObject({ limit: 0.7, limit_reset: null });

    // Disconnected over the renewal: the renewal holds the new period's allowance, the reconnect gets it.
    await disconnect(h, id, secret);
    h.appStore.notifications.set('renew', { type: 'DID_RENEW', subtype: null, sandbox: false, transaction: subscription({ periodId: 'txn-2', periodEndDay: '2027-03-15' }) });
    h.clock.current = new Date('2027-02-16T08:00:00Z');
    expect((await post(h.app, '/v1/notifications/apple', { signedPayload: 'renew' })).status).toBe(200);
    await post(h.app, '/v1/installs', { installId: id, platform: 'android', attestation: { kind: 'none' } }, secret);
    expect(h.openRouter.keys.get('hash3')).toMatchObject({ limit: 1.08 });
  });

  it('answers 401 without the right secret, 200 for a key-less install, and keeps the key when OpenRouter fails', async () => {
    const h = harness();
    await addInvite('DEL-0004');
    const id = '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0004';
    const secret = await register(h, id, 'DEL-0004');
    expect((await disconnect(h, id)).status).toBe(401);
    expect((await disconnect(h, id, 'wrong')).status).toBe(401);
    expect((await disconnect(h, '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0999', secret)).status).toBe(401);
    h.openRouter.failWith = { when: (r) => r.method === 'DELETE', status: 500 };
    expect((await disconnect(h, id, secret)).status).toBe(503);
    expect(await installRow()).toMatchObject({ openrouter_key_hash: 'hash1', held_usd: null });
    h.openRouter.failWith = null;
    expect((await disconnect(h, id, secret)).status).toBe(200);
    expect((await disconnect(h, id, secret)).status).toBe(200);
    expect(h.openRouter.count('DELETE', /^\/keys\//)).toBe(2);
  });

  it('answers 409 no_key when a key-less install redeems a code', async () => {
    const h = harness();
    await addInvite('DEL-0005');
    await addInvite('DEL-0006', { allowanceUsd: 2 });
    const id = '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0005';
    const secret = await register(h, id, 'DEL-0005');
    await disconnect(h, id, secret);
    const response = await post(h.app, `/v1/installs/${id}/invite`, { inviteCode: 'DEL-0006' }, secret);
    expect(response.status).toBe(409);
    expect(await response.json()).toEqual({ error: 'no_key' });
  });
});

describe('the clean-up of unused keys', () => {
  it('deletes a key whose usage stayed the same for 60 days, holding what was left, and moves the mark of a used one', async () => {
    const h = harness();
    await addInvite('CLN-0001', { allowanceUsd: 0.5, monthly: false, maxUses: 5 });
    const idle = '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0101';
    const busy = '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0102';
    const idleSecret = await register(h, idle, 'CLN-0001');
    await register(h, busy, 'CLN-0001');
    h.openRouter.keys.get('hash2')!.usage = 0.2;

    // 59 days later nothing is looked at.
    h.clock.current = new Date('2027-03-15T10:00:00Z');
    expect(await cleanUpUnusedKeys(h.deps, { unusedDays: 60, batch: 20 })).toEqual({ checked: 0, deleted: 0, used: 0, failed: 0 });

    h.clock.current = new Date('2027-03-16T10:00:00Z');
    expect(await cleanUpUnusedKeys(h.deps, { unusedDays: 60, batch: 20 })).toEqual({ checked: 2, deleted: 1, used: 1, failed: 0 });
    expect([...h.openRouter.keys.keys()]).toEqual(['hash2']);
    const rows = (await env.DB.prepare('SELECT install_hash, openrouter_key_hash, held_usd, usage_mark, usage_mark_day FROM installs').all()).results;
    const idleHash = await h.secrets.hash('install', idle);
    expect(rows.find((r) => r.install_hash === idleHash)).toMatchObject({ openrouter_key_hash: null, held_usd: 0.5 });
    expect(rows.find((r) => r.install_hash !== idleHash)).toMatchObject({ openrouter_key_hash: 'hash2', usage_mark: 0.2, usage_mark_day: '2027-03-16' });

    // The family comes back: a reconnect gets the held one-off amount.
    const again = await post(h.app, '/v1/installs', { installId: idle, platform: 'android', attestation: { kind: 'none' } }, idleSecret);
    expect(again.status).toBe(201);
    expect(h.openRouter.keys.get('hash3')).toMatchObject({ limit: 0.5, limit_reset: null });
  });

  it('looks at no more than a batch per run and counts OpenRouter failures for the next run', async () => {
    const h = harness();
    await addInvite('CLN-0002', { maxUses: 5 });
    for (let i = 0; i < 3; i++) await register(h, `7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c020${i}`, 'CLN-0002');
    h.clock.current = new Date('2027-04-01T10:00:00Z');
    h.openRouter.failWith = { when: (r) => r.method === 'GET', status: 502 };
    expect(await cleanUpUnusedKeys(h.deps, { unusedDays: 60, batch: 2 })).toEqual({ checked: 2, deleted: 0, used: 0, failed: 2 });
    h.openRouter.failWith = null;
    expect(await cleanUpUnusedKeys(h.deps, { unusedDays: 60, batch: 5 })).toEqual({ checked: 3, deleted: 3, used: 0, failed: 0 });
    expect(h.openRouter.keys.size).toBe(0);
  });
});

describe('the starter switch', () => {
  it('answers 403 invite_required without a code while the starter is off, and still registers with a code', async () => {
    const h = harness({ starterEnabled: false });
    const nonce = 'any-nonce';
    h.playIntegrity.nonce = nonce;
    const refused = await post(h.app, '/v1/installs', {
      installId: '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0301',
      platform: 'android',
      attestation: { kind: 'playIntegrity', token: 'valid-token' },
    });
    expect(refused.status).toBe(403);
    expect(await refused.json()).toEqual({ error: 'invite_required' });
    expect(h.openRouter.count('POST', /^\/keys$/)).toBe(0);
    await addInvite('BETA-ONLY');
    await register(h, '7b1b7c1e-8a4d-4f2b-9c6e-1d2a3b4c0302', 'BETA-ONLY');
    expect(h.openRouter.keys.size).toBe(1);
  });
});
