// SPDX-License-Identifier: AGPL-3.0-or-later
// The OpenRouter adapter's requests against the shapes in OpenRouter's API reference (no live call).
import { describe, expect, it } from 'vitest';
import { OpenRouterProvisioner } from '../src/adapters/openrouter.ts';
import { Unavailable } from '../src/ports.ts';
import { FakeOpenRouter, GUARDRAIL } from './support/fakes.ts';

function provisioner(fake: FakeOpenRouter) {
  return new OpenRouterProvisioner({ apiBase: 'https://openrouter.test/api/v1', managementKey: 'mgmt', guardrailId: GUARDRAIL }, fake.fetch);
}

describe('OpenRouterProvisioner', () => {
  it('creates a key with the limit and assigns the guardrail', async () => {
    const fake = new FakeOpenRouter();
    expect(await provisioner(fake).create({ name: 'kritzel-0123abcd', limitUsd: 1, reset: 'monthly' })).toEqual({ key: 'sk-or-v1-fake1', hash: 'hash1' });
    expect(fake.requests).toEqual([
      { method: 'POST', path: '/keys', auth: 'Bearer mgmt', body: { name: 'kritzel-0123abcd', limit: 1, limit_reset: 'monthly', include_byok_in_limit: false } },
      { method: 'POST', path: `/guardrails/${GUARDRAIL}/assignments/keys`, auth: 'Bearer mgmt', body: { key_hashes: ['hash1'] } },
    ]);
  });

  it('sends limit_reset null for a one-off limit', async () => {
    const fake = new FakeOpenRouter();
    await provisioner(fake).create({ name: 'n', limitUsd: 0.05, reset: 'never' });
    expect((fake.requests[0]!.body as { limit_reset: unknown }).limit_reset).toBeNull();
  });

  it('reads the limit and what is left, null for a gone key', async () => {
    const fake = new FakeOpenRouter();
    const p = provisioner(fake);
    const { hash } = await p.create({ name: 'n', limitUsd: 0.05, reset: 'never' });
    fake.keys.get(hash)!.usage = 0.01;
    const limit = await p.limitOf(hash);
    expect(limit).toMatchObject({ limitUsd: 0.05, reset: 'never' });
    expect(limit!.remainingUsd).toBeCloseTo(0.04);
    expect(await p.limitOf('gone')).toBeNull();
    expect(fake.requests.at(-1)).toMatchObject({ method: 'GET', path: '/keys/gone' });
  });

  it('changes a limit with PATCH and deletes with DELETE (a gone key counts as deleted)', async () => {
    const fake = new FakeOpenRouter();
    const p = provisioner(fake);
    const { hash } = await p.create({ name: 'n', limitUsd: 0.05, reset: 'never' });
    await p.setLimit(hash, { limitUsd: 1, reset: 'monthly' });
    expect(fake.requests.at(-1)).toEqual({ method: 'PATCH', path: `/keys/${hash}`, auth: 'Bearer mgmt', body: { limit: 1, limit_reset: 'monthly' } });
    await p.delete(hash);
    await p.delete(hash);
    expect(fake.count('DELETE', /^\/keys\/hash1$/)).toBe(2);
  });

  it('throws Unavailable on errors and network failures', async () => {
    const fake = new FakeOpenRouter();
    fake.failWith = { when: () => true, status: 429 };
    await expect(provisioner(fake).create({ name: 'n', limitUsd: 1, reset: 'monthly' })).rejects.toBeInstanceOf(Unavailable);
    await expect(provisioner(fake).setLimit('h', { limitUsd: 1, reset: 'monthly' })).rejects.toBeInstanceOf(Unavailable);
    const offline = new OpenRouterProvisioner({ apiBase: 'https://x', managementKey: 'm', guardrailId: 'g' }, async () => {
      throw new TypeError('network');
    });
    await expect(offline.limitOf('h')).rejects.toBeInstanceOf(Unavailable);
  });

  it('refuses to run without the management key or the guardrail', () => {
    expect(() => new OpenRouterProvisioner({ apiBase: 'x', managementKey: '', guardrailId: 'g' })).toThrow();
    expect(() => new OpenRouterProvisioner({ apiBase: 'x', managementKey: 'm', guardrailId: '' })).toThrow();
  });
});
