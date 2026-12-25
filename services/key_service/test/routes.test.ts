// SPDX-License-Identifier: AGPL-3.0-or-later
// The plan's acceptance cases through the HTTP routes, on the test D1 database, with OpenRouter, App Attest and Play
// Integrity faked.
import { env } from 'cloudflare:workers';
import { describe, expect, it } from 'vitest';
import { GUARDRAIL, addInvite, harness, post } from './support/fakes.ts';

const iosNone = (installId: string, inviteCode?: string) => ({
  installId,
  platform: 'ios',
  attestation: { kind: 'none' },
  ...(inviteCode === undefined ? {} : { inviteCode }),
});

async function challenge(app: ReturnType<typeof harness>['app']): Promise<string> {
  const response = await app.request('/v1/challenge');
  expect(response.status).toBe(200);
  return ((await response.json()) as { challenge: string }).challenge;
}

describe('POST /v1/installs', () => {
  it('registers with a valid invite code: a key, a secret and the allowance; one create with the limit and the guardrail', async () => {
    const h = harness();
    await addInvite('BETA-0001');
    const response = await post(h.app, '/v1/installs', iosNone('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d01', 'beta-0001'));
    expect(response.status).toBe(201);
    const body = (await response.json()) as { openRouterKey: string; installSecret: string; allowance: unknown };
    expect(body.openRouterKey).toBe('sk-or-v1-fake1');
    expect(body.installSecret).toMatch(/^[A-Za-z0-9_-]{43}$/);
    expect(body.allowance).toEqual({ kind: 'invite', limitUsd: 1, resets: 'monthly' });

    const creates = h.openRouter.requests.filter((r) => r.method === 'POST' && r.path === '/keys');
    expect(creates).toHaveLength(1);
    expect(creates[0]!.auth).toBe('Bearer mgmt-test');
    expect(creates[0]!.body).toEqual({ name: expect.stringMatching(/^kritzel-[0-9a-f]{8}$/), limit: 1, limit_reset: 'monthly', include_byok_in_limit: false });
    const assignments = h.openRouter.requests.filter((r) => r.path === `/guardrails/${GUARDRAIL}/assignments/keys`);
    expect(assignments).toHaveLength(1);
    expect(assignments[0]!.body).toEqual({ key_hashes: ['hash1'] });
    expect(h.openRouter.keys.get('hash1')!.guardrail).toBe(GUARDRAIL);

    const row = await env.DB.prepare('SELECT * FROM installs').first<Record<string, unknown>>();
    expect(row).toMatchObject({ platform: 'ios', openrouter_key_hash: 'hash1', allowance_kind: 'invite', created_day: '2027-01-15' });
    expect(String(row!.install_hash)).not.toContain('3f0b7c1e');
    const invite = await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>();
    expect(invite!.uses).toBe(1);
  });

  it('rotates the key of a known install that presents its secret: old key deleted, new one returned', async () => {
    const h = harness();
    await addInvite('ROTATE01');
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d02';
    const first = (await (await post(h.app, '/v1/installs', iosNone(installId, 'ROTATE01'))).json()) as { installSecret: string };
    const again = await post(h.app, '/v1/installs', iosNone(installId), first.installSecret);
    expect(again.status).toBe(201);
    const body = (await again.json()) as { openRouterKey: string; installSecret: string; allowance: unknown };
    expect(body.openRouterKey).toBe('sk-or-v1-fake2');
    expect(body.installSecret).toBe(first.installSecret);
    expect(body.allowance).toEqual({ kind: 'invite', limitUsd: 1, resets: 'monthly' });
    expect([...h.openRouter.keys.keys()]).toEqual(['hash2']);
    expect(h.openRouter.count('DELETE', /^\/keys\/hash1$/)).toBe(1);
    const row = await env.DB.prepare('SELECT openrouter_key_hash, rotated_month, rotations FROM installs').first();
    expect(row).toEqual({ openrouter_key_hash: 'hash2', rotated_month: '2027-01', rotations: 1 });
    // The invite was used once, not again by the rotation.
    expect((await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>())!.uses).toBe(1);
  });

  it('answers 409 for a known install without its secret or with a wrong one', async () => {
    const h = harness();
    await addInvite('SECRET01');
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d03';
    await post(h.app, '/v1/installs', iosNone(installId, 'SECRET01'));
    for (const secret of [undefined, 'wrong-secret']) {
      const response = await post(h.app, '/v1/installs', iosNone(installId, 'SECRET01'), secret);
      expect(response.status).toBe(409);
      expect(await response.json()).toEqual({ error: 'install_secret_mismatch' });
    }
    expect(h.openRouter.count('POST', /^\/keys$/)).toBe(1);
  });

  it('caps rotations per install and month', async () => {
    const h = harness();
    await addInvite('ROTCAP01');
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d04';
    const { installSecret } = (await (await post(h.app, '/v1/installs', iosNone(installId, 'ROTCAP01'))).json()) as { installSecret: string };
    expect((await post(h.app, '/v1/installs', iosNone(installId), installSecret)).status).toBe(201);
    const capped = await post(h.app, '/v1/installs', iosNone(installId), installSecret);
    expect(capped.status).toBe(429);
    expect(await capped.json()).toEqual({ error: 'rotation_cap' });
    h.clock.current = new Date('2027-02-01T00:00:01Z');
    expect((await post(h.app, '/v1/installs', iosNone(installId), installSecret)).status).toBe(201);
  });

  it('carries only what is left of a starter over to the rotated key', async () => {
    const h = harness();
    h.playIntegrity.nonce = await challenge(h.app);
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d05';
    const registered = await post(h.app, '/v1/installs', { installId, platform: 'android', attestation: { kind: 'playIntegrity', token: 't' } });
    const { installSecret } = (await registered.json()) as { installSecret: string };
    h.openRouter.keys.get('hash1')!.usage = 0.03;
    expect((await post(h.app, '/v1/installs', { installId, platform: 'android', attestation: { kind: 'none' } }, installSecret)).status).toBe(201);
    expect(h.openRouter.keys.get('hash2')!.limit).toBeCloseTo(0.02);
    expect(h.openRouter.keys.get('hash2')!.limit_reset).toBeNull();
  });

  it('answers 403 without an attestation and without an invite', async () => {
    const h = harness();
    const response = await post(h.app, '/v1/installs', iosNone('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d06'));
    expect(response.status).toBe(403);
    expect(await response.json()).toEqual({ error: 'attestation_required' });
    expect(h.openRouter.requests).toHaveLength(0);
  });

  it('gives the starter for a valid App Attest attestation on a fresh challenge, once per challenge', async () => {
    const h = harness();
    const fresh = await challenge(h.app);
    const body = {
      installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d07',
      platform: 'ios',
      attestation: { kind: 'appAttest', keyId: 'a2V5', attestationObject: 'b2Jq', challenge: fresh },
    };
    const response = await post(h.app, '/v1/installs', body);
    expect(response.status).toBe(201);
    expect(((await response.json()) as { allowance: unknown }).allowance).toEqual({ kind: 'starter', limitUsd: 0.05, resets: 'never' });
    expect(h.openRouter.keys.get('hash1')).toMatchObject({ limit: 0.05, limit_reset: null, guardrail: GUARDRAIL });
    expect((await env.DB.prepare('SELECT attest_key_id FROM installs').first())!).toEqual({ attest_key_id: 'a2V5' });

    // The same challenge can't be used again.
    const replay = await post(h.app, '/v1/installs', { ...body, installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d17' });
    expect(replay.status).toBe(403);
    expect(await replay.json()).toEqual({ error: 'attestation_invalid' });
  });

  it('refuses an invalid attestation, an expired challenge and an attestation of the other platform', async () => {
    const h = harness();
    h.appAttest.verdict = { ok: false, reason: 'invalid' };
    const invalid = await post(h.app, '/v1/installs', {
      installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d08',
      platform: 'ios',
      attestation: { kind: 'appAttest', keyId: 'a', attestationObject: 'b', challenge: await challenge(h.app) },
    });
    expect(invalid.status).toBe(403);

    h.appAttest.verdict = { ok: true };
    const old = await challenge(h.app);
    h.clock.current = new Date(h.clock.current.getTime() + 301_000);
    const expired = await post(h.app, '/v1/installs', {
      installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d09',
      platform: 'ios',
      attestation: { kind: 'appAttest', keyId: 'a', attestationObject: 'b', challenge: old },
    });
    expect(expired.status).toBe(403);

    h.playIntegrity.nonce = await challenge(h.app);
    const wrongPlatform = await post(h.app, '/v1/installs', {
      installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d10',
      platform: 'ios',
      attestation: { kind: 'playIntegrity', token: 't' },
    });
    expect(wrongPlatform.status).toBe(403);
    expect(h.openRouter.requests).toHaveLength(0);
  });

  it('gives the starter for a valid Play Integrity token whose nonce is a fresh challenge', async () => {
    const h = harness();
    h.playIntegrity.nonce = 'not-a-challenge';
    const unknownNonce = await post(h.app, '/v1/installs', {
      installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d11',
      platform: 'android',
      attestation: { kind: 'playIntegrity', token: 't' },
    });
    expect(unknownNonce.status).toBe(403);
    h.playIntegrity.nonce = await challenge(h.app);
    const ok = await post(h.app, '/v1/installs', {
      installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d11',
      platform: 'android',
      attestation: { kind: 'playIntegrity', token: 't' },
    });
    expect(ok.status).toBe(201);
    expect(((await ok.json()) as { allowance: { kind: string } }).allowance.kind).toBe('starter');
  });

  it('answers 503 when Play Integrity is not configured or unreachable, and stores nothing', async () => {
    const h = harness();
    h.playIntegrity.unavailable = true;
    const response = await post(h.app, '/v1/installs', {
      installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d12',
      platform: 'android',
      attestation: { kind: 'playIntegrity', token: 't' },
    });
    expect(response.status).toBe(503);
    expect(await response.json()).toEqual({ error: 'unavailable' });
    expect(await env.DB.prepare('SELECT COUNT(*) AS n FROM installs').first()).toEqual({ n: 0 });
  });

  it('answers 429 over the daily cap of new keys (rotations included) and starts again the next day', async () => {
    const h = harness({ maxNewKeysPerDay: 2 });
    await addInvite('DAILYCAP', { maxUses: 10 });
    const ids = ['3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d21', '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d22', '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d23'];
    const first = (await (await post(h.app, '/v1/installs', iosNone(ids[0]!, 'DAILYCAP'))).json()) as { installSecret: string };
    expect((await post(h.app, '/v1/installs', iosNone(ids[1]!, 'DAILYCAP'))).status).toBe(201);
    const capped = await post(h.app, '/v1/installs', iosNone(ids[2]!, 'DAILYCAP'));
    expect(capped.status).toBe(429);
    expect(await capped.json()).toEqual({ error: 'daily_cap' });
    expect((await post(h.app, '/v1/installs', iosNone(ids[0]!), first.installSecret)).status).toBe(429);
    // The refused registration gave its invite use back.
    expect((await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>())!.uses).toBe(2);
    h.clock.current = new Date('2027-01-16T00:00:00Z');
    expect((await post(h.app, '/v1/installs', iosNone(ids[2]!, 'DAILYCAP'))).status).toBe(201);
  });

  it('answers 410 for an invite code that is used up, expired or unknown', async () => {
    const h = harness();
    await addInvite('USEDUP01', { maxUses: 2, uses: 2 });
    await addInvite('EXPIRED1', { expiresDay: '2027-01-14' });
    const cases: [string, string][] = [
      ['USEDUP01', 'invite_used_up'],
      ['EXPIRED1', 'invite_expired'],
      ['NOSUCH01', 'invite_unknown'],
    ];
    for (const [code, error] of cases) {
      const response = await post(h.app, '/v1/installs', iosNone('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d31', code));
      expect(response.status).toBe(410);
      expect(await response.json()).toEqual({ error });
    }
    expect(h.openRouter.requests).toHaveLength(0);
  });

  it('accepts a used invite code on other installs of the same family up to max_uses', async () => {
    const h = harness();
    await addInvite('FAMILY01', { maxUses: 3 });
    for (const n of [1, 2, 3]) {
      expect((await post(h.app, '/v1/installs', iosNone(`3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d4${n}`, 'FAMILY01'))).status).toBe(201);
    }
    const fourth = await post(h.app, '/v1/installs', iosNone('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d44', 'FAMILY01'));
    expect(fourth.status).toBe(410);
    expect(await fourth.json()).toEqual({ error: 'invite_used_up' });
  });

  it('answers 503 and stores nothing when OpenRouter fails; the reservations are given back', async () => {
    const h = harness();
    await addInvite('OUTAGE01', { maxUses: 1 });
    h.openRouter.failWith = { when: (r) => r.method === 'POST' && r.path === '/keys', status: 500 };
    const response = await post(h.app, '/v1/installs', iosNone('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d51', 'OUTAGE01'));
    expect(response.status).toBe(503);
    expect(await env.DB.prepare('SELECT COUNT(*) AS n FROM installs').first()).toEqual({ n: 0 });
    expect((await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>())!.uses).toBe(0);
    expect((await env.DB.prepare('SELECT count FROM new_keys').first<{ count: number }>())!.count).toBe(0);
  });

  it('deletes a key whose guardrail assignment failed', async () => {
    const h = harness();
    await addInvite('GUARD001');
    h.openRouter.failWith = { when: (r) => r.path.startsWith('/guardrails/'), status: 500 };
    const response = await post(h.app, '/v1/installs', iosNone('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d52', 'GUARD001'));
    expect(response.status).toBe(503);
    expect(h.openRouter.keys.size).toBe(0);
    expect(h.openRouter.count('DELETE', /^\/keys\/hash1$/)).toBe(1);
  });

  it('deletes the new key again when D1 fails after it was made, and gives the reservations back', async () => {
    const h = harness();
    await addInvite('D1FAIL01');
    await env.DB.prepare("CREATE TRIGGER block_insert BEFORE INSERT ON installs BEGIN SELECT RAISE(ABORT, 'simulated D1 failure'); END").run();
    try {
      const response = await post(h.app, '/v1/installs', iosNone('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d53', 'D1FAIL01'));
      expect(response.status).toBe(503);
      expect(h.openRouter.keys.size).toBe(0);
      expect(h.openRouter.count('DELETE', /^\/keys\/hash1$/)).toBe(1);
      expect((await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>())!.uses).toBe(0);
      expect((await env.DB.prepare('SELECT count FROM new_keys').first<{ count: number }>())!.count).toBe(0);
    } finally {
      await env.DB.prepare('DROP TRIGGER block_insert').run();
    }
  });

  it('answers 400 for a malformed request and 413 for a large one', async () => {
    const h = harness();
    const bad = await post(h.app, '/v1/installs', { installId: 'not-a-uuid', platform: 'ios', attestation: { kind: 'none' } });
    expect(bad.status).toBe(400);
    expect(await bad.json()).toEqual({ error: 'invalid_request' });
    const large = await post(h.app, '/v1/installs', { ...iosNone('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d61'), pad: 'x'.repeat(40_000) });
    expect(large.status).toBe(413);
  });

  it('answers 429 when the per-connection limit is reached', async () => {
    const h = harness();
    h.allowed.value = false;
    const response = await post(h.app, '/v1/installs', iosNone('3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d62'));
    expect(response.status).toBe(429);
    expect(await response.json()).toEqual({ error: 'rate_limited' });
    expect((await h.app.request('/v1/health')).status).toBe(200);
  });
  it('lets only one of two rotations that run at once win; the loser deletes its key and gives the slot back', async () => {
    const h = harness({ maxRotationsPerMonth: 5 });
    await addInvite('RACE0001');
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d63';
    const { installSecret } = (await (await post(h.app, '/v1/installs', iosNone(installId, 'RACE0001'))).json()) as { installSecret: string };
    // The other rotation lands while this one makes its key.
    h.openRouter.onRequest = async (r) => {
      if (r.method === 'POST' && r.path === '/keys') await env.DB.prepare('UPDATE installs SET version = version + 1').run();
    };
    const response = await post(h.app, '/v1/installs', iosNone(installId), installSecret);
    expect(response.status).toBe(409);
    expect(await response.json()).toEqual({ error: 'install_busy' });
    expect([...h.openRouter.keys.keys()]).toEqual(['hash1']);
    expect(await env.DB.prepare('SELECT openrouter_key_hash, rotations FROM installs').first()).toEqual({ openrouter_key_hash: 'hash1', rotations: 0 });
    expect((await env.DB.prepare('SELECT count FROM new_keys').first<{ count: number }>())!.count).toBe(1);
  });

  it('makes no key when a one-off allowance is spent (410), and uses neither a slot nor a rotation', async () => {
    const h = harness();
    h.playIntegrity.nonce = await challenge(h.app);
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d64';
    const { installSecret } = (await (
      await post(h.app, '/v1/installs', { installId, platform: 'android', attestation: { kind: 'playIntegrity', token: 't' } })
    ).json()) as { installSecret: string };
    h.openRouter.keys.get('hash1')!.usage = 0.05;
    const response = await post(h.app, '/v1/installs', { installId, platform: 'android', attestation: { kind: 'none' } }, installSecret);
    expect(response.status).toBe(410);
    expect(await response.json()).toEqual({ error: 'allowance_spent' });
    expect(h.openRouter.count('POST', /^\/keys$/)).toBe(1);
    expect((await env.DB.prepare('SELECT count FROM new_keys').first<{ count: number }>())!.count).toBe(1);
    expect((await env.DB.prepare('SELECT rotations FROM installs').first<{ rotations: number }>())!.rotations).toBe(0);
  });
});

describe('POST /v1/installs/{installId}/invite', () => {
  async function starterInstall(h: ReturnType<typeof harness>, installId: string): Promise<string> {
    h.playIntegrity.nonce = await challenge(h.app);
    const response = await post(h.app, '/v1/installs', { installId, platform: 'android', attestation: { kind: 'playIntegrity', token: 't' } });
    return ((await response.json()) as { installSecret: string }).installSecret;
  }

  it('raises a starter install to the invite allowance; redeeming the same code again uses nothing', async () => {
    const h = harness();
    await addInvite('LATER001', { allowanceUsd: 1.5 });
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d71';
    const secret = await starterInstall(h, installId);
    const response = await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'later-001' }, secret);
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ allowance: { kind: 'invite', limitUsd: 1.5, resets: 'monthly' } });
    const patch = h.openRouter.requests.find((r) => r.method === 'PATCH');
    expect(patch).toEqual({ method: 'PATCH', path: '/keys/hash1', auth: 'Bearer mgmt-test', body: { limit: 1.5, limit_reset: 'monthly' } });
    expect((await env.DB.prepare('SELECT allowance_kind FROM installs').first())!).toEqual({ allowance_kind: 'invite' });

    const again = await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'LATER001' }, secret);
    expect(again.status).toBe(200);
    expect((await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>())!.uses).toBe(1);
    expect(h.openRouter.count('PATCH', /.*/)).toBe(1);
  });

  it('answers 410 for a used-up code and 401 without the right secret', async () => {
    const h = harness();
    await addInvite('FULL0001', { maxUses: 1, uses: 1 });
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d72';
    const secret = await starterInstall(h, installId);
    const full = await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'FULL0001' }, secret);
    expect(full.status).toBe(410);
    expect(await full.json()).toEqual({ error: 'invite_used_up' });
    expect((await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'FULL0001' }, 'nope')).status).toBe(401);
    expect((await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'FULL0001' })).status).toBe(401);
    expect((await post(h.app, '/v1/installs/3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d79/invite', { inviteCode: 'FULL0001' }, secret)).status).toBe(401);
  });

  it('adds only the increase of a better one-off code to a rotated key, and leaves a smaller code unused', async () => {
    const h = harness();
    await addInvite('ONEOFF01', { allowanceUsd: 1, monthly: false });
    await addInvite('SMALL001', { allowanceUsd: 0.1, monthly: false });
    await addInvite('LARGER01', { allowanceUsd: 2, monthly: false });
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d74';
    const { installSecret } = (await (await post(h.app, '/v1/installs', iosNone(installId, 'ONEOFF01'))).json()) as { installSecret: string };
    h.openRouter.keys.get('hash1')!.usage = 0.95;
    expect((await post(h.app, '/v1/installs', iosNone(installId), installSecret)).status).toBe(201);
    expect(h.openRouter.keys.get('hash2')!.limit).toBeCloseTo(0.05);

    const small = await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'SMALL001' }, installSecret);
    expect(small.status).toBe(200);
    expect(await small.json()).toEqual({ allowance: { kind: 'invite', limitUsd: 1, resets: 'never' } });
    expect(h.openRouter.count('PATCH', /.*/)).toBe(0);
    expect(await env.DB.prepare('SELECT uses FROM invites WHERE allowance_usd = 0.1').first()).toEqual({ uses: 0 });

    const larger = await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'LARGER01' }, installSecret);
    expect(await larger.json()).toEqual({ allowance: { kind: 'invite', limitUsd: 2, resets: 'never' } });
    expect(h.openRouter.keys.get('hash2')!.limit).toBeCloseTo(1.05);
    expect(h.openRouter.keys.get('hash2')!.limit_reset).toBeNull();
  });

  it('puts the limit back and gives the use back when D1 fails after the limit was raised', async () => {
    const h = harness();
    await addInvite('D1REDEEM');
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d75';
    const secret = await starterInstall(h, installId);
    await env.DB.prepare("CREATE TRIGGER block_use BEFORE INSERT ON invite_uses BEGIN SELECT RAISE(ABORT, 'simulated D1 failure'); END").run();
    try {
      const response = await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'D1REDEEM' }, secret);
      expect(response.status).toBe(503);
      expect(h.openRouter.keys.get('hash1')).toMatchObject({ limit: 0.05, limit_reset: null });
      expect((await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>())!.uses).toBe(0);
      expect((await env.DB.prepare('SELECT allowance_kind FROM installs').first())!).toEqual({ allowance_kind: 'starter' });
    } finally {
      await env.DB.prepare('DROP TRIGGER block_use').run();
    }
  });

  it('answers 409 and puts the limit back when a rotation lands in between', async () => {
    const h = harness();
    await addInvite('RACE0002');
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d76';
    const secret = await starterInstall(h, installId);
    h.openRouter.onRequest = async (r) => {
      if (r.method === 'PATCH' && (r.body as { limit: number }).limit === 1) {
        await env.DB.prepare('UPDATE installs SET version = version + 1').run();
      }
    };
    const response = await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'RACE0002' }, secret);
    expect(response.status).toBe(409);
    expect(await response.json()).toEqual({ error: 'install_busy' });
    expect(h.openRouter.keys.get('hash1')).toMatchObject({ limit: 0.05, limit_reset: null });
    expect((await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>())!.uses).toBe(0);
    expect(await env.DB.prepare('SELECT COUNT(*) AS n FROM invite_uses').first()).toEqual({ n: 0 });
  });

  it('answers 200 when the same code is redeemed at the same moment from the same install (the twin wins)', async () => {
    const h = harness();
    await addInvite('TWIN0001');
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d77';
    const secret = await starterInstall(h, installId);
    const code = await h.secrets.hash('invite', 'TWIN0001');
    const install = await h.secrets.hash('install', installId);
    h.openRouter.onRequest = async (r) => {
      if (r.method !== 'PATCH') return;
      // The twin request records the same code (with its own use) while this one raises the limit.
      await env.DB.batch([
        env.DB.prepare('INSERT INTO invite_uses (code_hash, install_hash) VALUES (?, ?)').bind(code, install),
        env.DB.prepare("UPDATE installs SET version = version + 1, allowance_kind = 'invite'"),
        env.DB.prepare('UPDATE invites SET uses = uses + 1'),
      ]);
    };
    const response = await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'TWIN0001' }, secret);
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ allowance: { kind: 'invite', limitUsd: 1, resets: 'monthly' } });
    expect(h.openRouter.keys.get('hash1')).toMatchObject({ limit: 1, limit_reset: 'monthly' });
    expect((await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>())!.uses).toBe(1);
  });

  it('gives the use back when OpenRouter fails', async () => {
    const h = harness();
    await addInvite('PATCHERR');
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d73';
    const secret = await starterInstall(h, installId);
    h.openRouter.failWith = { when: (r) => r.method === 'PATCH', status: 502 };
    expect((await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'PATCHERR' }, secret)).status).toBe(503);
    expect((await env.DB.prepare('SELECT uses FROM invites').first<{ uses: number }>())!.uses).toBe(0);
    expect(await env.DB.prepare('SELECT COUNT(*) AS n FROM invite_uses').first()).toEqual({ n: 0 });
  });
});

describe('GET /v1/challenge and /v1/health', () => {
  it('stores a challenge for 5 minutes and drops expired ones', async () => {
    const h = harness();
    const first = await challenge(h.app);
    h.clock.current = new Date(h.clock.current.getTime() + 301_000);
    const second = await challenge(h.app);
    expect(second).not.toBe(first);
    const { results } = await env.DB.prepare('SELECT challenge, expires_at FROM challenges').all<{ challenge: string; expires_at: number }>();
    expect(results.map((r) => r.challenge)).toEqual([second]);
    expect(results[0]!.expires_at).toBe(Math.floor(h.clock.current.getTime() / 1000) + 300);
  });

  it('answers health without touching the ports, and no-store everywhere', async () => {
    const h = harness();
    const response = await h.app.request('/v1/health');
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ ok: true, version: '0.1.0' });
    expect(response.headers.get('Cache-Control')).toBe('no-store');
    expect((await h.app.request('/nope')).status).toBe(404);
  });
});
