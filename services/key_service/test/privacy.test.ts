// SPDX-License-Identifier: AGPL-3.0-or-later
// Privacy by construction (ADR-0027): nothing logs or keeps an IP address, a header or a request body. Source checks
// over src/ and wrangler.toml, and a run that records every log line of a registration.
import { afterEach, describe, expect, it, vi } from 'vitest';
import wrangler from '../wrangler.toml?raw';
import { addInvite, harness, post } from './support/fakes.ts';

const sources = import.meta.glob<string>('../src/**/*.ts', { query: '?raw', import: 'default', eager: true });
const file = (name: string) => sources[`../src/${name}`]!;

describe('sources', () => {
  it('sees the whole source tree', () => {
    expect(Object.keys(sources)).toEqual(expect.arrayContaining(['../src/app.ts', '../src/index.ts', '../src/log.ts', '../src/adapters/d1.ts']));
  });

  it('calls console only in src/log.ts', () => {
    const offenders = Object.entries(sources)
      .filter(([path, text]) => path !== '../src/log.ts' && /\bconsole\s*[.[]/.test(text))
      .map(([path]) => path);
    expect(offenders).toEqual([]);
  });

  it('logs only a route template, a status and a duration', () => {
    expect(file('log.ts')).toMatch(/export function logRequest\(route: string, status: number, durationMs: number\): void/);
    const calls = Object.entries(sources)
      .filter(([path]) => path !== '../src/log.ts')
      .flatMap(([, text]) => text.match(/logRequest\([^;]*\);/g) ?? []);
    expect(calls).toEqual(['logRequest(routePath(c, -1), c.res.status, Date.now() - started);']);
  });

  it('reads the connection address only to hash it for the in-memory rate limiter', () => {
    const header = /cf-connecting-ip|x-forwarded-for|x-real-ip|true-client-ip|forwarded/i;
    for (const [path, text] of Object.entries(sources)) {
      for (const line of text.split('\n').filter((l) => header.test(l) && !l.trim().startsWith('//'))) {
        expect(path).toBe('../src/index.ts');
        expect(line).toContain("secrets.hash('rate', request.headers.get('cf-connecting-ip')");
      }
    }
    expect(file('adapters/d1.ts')).not.toMatch(/\b(ip|agent|body|header)\b/i);
  });

  it('keeps observability off, declares the rate limiter and holds no secret in wrangler.toml', () => {
    expect(wrangler).toMatch(/\[observability\]\s*\nenabled = false/);
    expect(wrangler).not.toMatch(/enabled\s*=\s*true/);
    expect(wrangler).not.toMatch(/\[observability\.logs\]/);
    expect(wrangler).toMatch(/\[\[ratelimits\]\]\s*\nname = "RATE_LIMITER"/);
    expect(wrangler).not.toMatch(/^\s*(OPENROUTER_MANAGEMENT_KEY|GUARDRAIL_ID|INSTALL_PEPPER|GOOGLE_SERVICE_ACCOUNT_JSON)\s*=/m);
    expect(wrangler).not.toMatch(/sk-or-|BEGIN PRIVATE KEY/);
  });
});

describe('a registration', () => {
  afterEach(() => vi.restoreAllMocks());

  it('logs no install id, code, key, secret, address or body', async () => {
    const lines: string[] = [];
    vi.spyOn(console, 'log').mockImplementation((...args: unknown[]) => void lines.push(args.map(String).join(' ')));
    for (const method of ['info', 'warn', 'error', 'debug'] as const) {
      vi.spyOn(console, method).mockImplementation((...args: unknown[]) => void lines.push(args.map(String).join(' ')));
    }
    const h = harness();
    await addInvite('PRIVACY1');
    const installId = '3f0b7c1e-8a4d-4f2b-9c6e-1d2a3b4c5d81';
    const response = await h.app.request('/v1/installs', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'cf-connecting-ip': '203.0.113.7', 'User-Agent': 'KritzelTest/1' },
      body: JSON.stringify({ installId, platform: 'ios', attestation: { kind: 'none' }, inviteCode: 'PRIVACY1' }),
    });
    const { openRouterKey, installSecret } = (await response.json()) as { openRouterKey: string; installSecret: string };
    await post(h.app, `/v1/installs/${installId}/invite`, { inviteCode: 'PRIVACY1' }, installSecret);

    expect(lines).toEqual([
      expect.stringMatching(/^\{"route":"\/v1\/installs","status":201,"ms":\d+\}$/),
      expect.stringMatching(/^\{"route":"\/v1\/installs\/:installId\/invite","status":200,"ms":\d+\}$/),
    ]);
    const all = lines.join('\n');
    for (const secret of [installId, 'PRIVACY1', openRouterKey, installSecret, '203.0.113.7', 'KritzelTest']) {
      expect(all).not.toContain(secret);
    }
  });
});
