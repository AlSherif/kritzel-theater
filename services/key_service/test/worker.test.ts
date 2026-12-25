// SPDX-License-Identifier: AGPL-3.0-or-later
// The real Worker (src/index.ts) as wrangler.toml configures it, without any secret: it answers health and fails
// closed everywhere else.
import { exports } from 'cloudflare:workers';
import { describe, expect, it } from 'vitest';

describe('the Worker without secrets', () => {
  it('answers health', async () => {
    const response = await exports.default.fetch('https://keys.test/v1/health');
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ ok: true, version: '0.2.0' });
  });

  it('answers 503 for every other route, storing nothing', async () => {
    const register = await exports.default.fetch('https://keys.test/v1/installs', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d99', platform: 'ios', attestation: { kind: 'none' }, inviteCode: 'X' }),
    });
    expect(register.status).toBe(503);
    expect(await register.json()).toEqual({ error: 'unavailable' });
    expect((await exports.default.fetch('https://keys.test/v1/challenge')).status).toBe(503);
  });
});

describe('wrangler.toml for the beta', () => {
  it('runs the clean-up daily and starts with the starter and purchases off', async () => {
    const { default: wrangler } = await import('../wrangler.toml?raw');
    expect(wrangler).toMatch(/\[triggers\]\s*\ncrons = \["17 3 \* \* \*"\]/);
    expect(wrangler).toMatch(/^STARTER_ENABLED = "false"$/m);
    expect(wrangler).toMatch(/^PURCHASES_MODE = "off"$/m);
    expect(wrangler).toMatch(/^UNUSED_KEY_DAYS = "60"$/m);
  });
});
