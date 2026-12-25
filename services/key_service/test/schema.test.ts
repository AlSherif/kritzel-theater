// SPDX-License-Identifier: AGPL-3.0-or-later
// The D1 schema keeps nothing about a person: no column for an address, a user agent or a body (ADR-0027).
import { env } from 'cloudflare:workers';
import { describe, expect, it } from 'vitest';

describe('D1 schema', () => {
  it('has exactly the planned tables', async () => {
    const { results } = await env.DB.prepare(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE '_cf_%' AND name <> 'd1_migrations' ORDER BY name",
    ).all<{ name: string }>();
    expect(results.map((r) => r.name)).toEqual(['challenges', 'installs', 'invite_uses', 'invites', 'ledger', 'new_keys', 'subscriptions']);
  });

  it('has no column named like an IP address, a user agent, a body or a header', async () => {
    const { results: tables } = await env.DB.prepare(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE '_cf_%' AND name <> 'd1_migrations'",
    ).all<{ name: string }>();
    const columns: string[] = [];
    for (const { name } of tables) {
      const { results } = await env.DB.prepare(`PRAGMA table_info(${name})`).all<{ name: string }>();
      columns.push(...results.map((c) => `${name}.${c.name}`));
    }
    expect(columns.length).toBeGreaterThan(20);
    const suspicious = columns.filter((c) => /(^|[._])(ip|ips|ip_?addr\w*|address|addr|agent|user_?agent|ua|body|header\w*|email|name)($|_)/i.test(c));
    expect(suspicious).toEqual([]);
  });
});
