// SPDX-License-Identifier: AGPL-3.0-or-later
// The invite script's codes and SQL: only hashes are stored, and a code made by it registers through the routes.
import { env } from 'cloudflare:workers';
import { describe, expect, it } from 'vitest';
import { makeInvites, newCode } from '../scripts/make_invites.ts';
import { PEPPER, harness, post } from './support/fakes.ts';

const options = { count: 3, allowanceUsd: 1, maxUses: 3, expiresDay: '2027-06-30', monthly: true };

describe('make_invites', () => {
  it('makes readable codes of 50 random bits', () => {
    expect(newCode()).toMatch(/^[0-9A-HJKMNP-TV-Z]{4}-[0-9A-HJKMNP-TV-Z]{4}-[0-9A-HJKMNP-TV-Z]{2}$/);
  });

  it('prints SQL with hashes only, never the codes', async () => {
    const { codes, sql } = await makeInvites(options, PEPPER);
    expect(codes).toHaveLength(3);
    expect(sql.trim().split('\n')).toHaveLength(3);
    for (const code of codes) {
      expect(sql).not.toContain(code);
      expect(sql).not.toContain(code.replace(/-/g, ''));
    }
    expect(sql).toMatch(/^INSERT INTO invites \(code_hash, allowance_usd, monthly, max_uses, uses, expires_day\) VALUES \('[0-9a-f]{64}', 1, 1, 3, 0, '2027-06-30'\);$/m);
  });

  it('refuses bad options', async () => {
    await expect(makeInvites({ ...options, expiresDay: '30.06.2027' }, PEPPER)).rejects.toThrow('--expires');
    await expect(makeInvites({ ...options, count: 0 }, PEPPER)).rejects.toThrow('--count');
    await expect(makeInvites({ ...options, allowanceUsd: 0 }, PEPPER)).rejects.toThrow('--usd');
    await expect(makeInvites(options, 'short')).rejects.toThrow('INSTALL_PEPPER');
  });

  it('makes codes the service accepts, typed in any case and with or without dashes', async () => {
    const { codes, sql } = await makeInvites({ ...options, count: 1, monthly: false, allowanceUsd: 2 }, PEPPER);
    await env.DB.prepare(sql.trim()).run();
    const h = harness();
    const response = await post(h.app, '/v1/installs', {
      installId: '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d91',
      platform: 'android',
      attestation: { kind: 'none' },
      inviteCode: codes[0]!.toLowerCase().replace(/-/g, ' '),
    });
    expect(response.status).toBe(201);
    expect(((await response.json()) as { allowance: unknown }).allowance).toEqual({ kind: 'invite', limitUsd: 2, resets: 'never' });
  });
});
