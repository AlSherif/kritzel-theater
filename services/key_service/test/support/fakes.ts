// SPDX-License-Identifier: AGPL-3.0-or-later
// Fakes for the outside systems: an in-memory OpenRouter management API behind a fake fetch (so the real adapter's
// requests are what the tests check), attestation verifiers with a set verdict, a settable clock. Plus the wiring of
// the routes to these fakes and the test D1 database.
import { env } from 'cloudflare:workers';
import { D1Store } from '../../src/adapters/d1.ts';
import { OpenRouterProvisioner } from '../../src/adapters/openrouter.ts';
import { PepperedSecrets } from '../../src/adapters/secrets.ts';
import { createApp } from '../../src/app.ts';
import type { Deps } from '../../src/app.ts';
import { normalizeInviteCode } from '../../src/domain/rules.ts';
import type { Limits } from '../../src/domain/rules.ts';
import type { PurchaseConfig } from '../../src/domain/allowance.ts';
import type {
  AppAttestVerifier,
  AppStoreVerifier,
  AppleNotification,
  GooglePlayVerifier,
  PlayIntegrityVerifier,
  PushAuthenticator,
  StoreTransaction,
  StoreVerdict,
  Verdict,
} from '../../src/ports.ts';

export const GUARDRAIL = '6f1c2e9a-1b2c-4d5e-8f90-a1b2c3d4e5f6';
export const PEPPER = 'test-pepper-test-pepper-test-pepper-0001';

export interface RecordedRequest {
  method: string;
  path: string;
  auth: string | null;
  body: unknown;
}

export interface FakeKey {
  name: string;
  limit: number | null;
  limit_reset: string | null;
  usage: number;
  guardrail: string | null;
}

/** OpenRouter's management API in memory: keys, limits, guardrail assignments, and failures on demand. */
export class FakeOpenRouter {
  readonly requests: RecordedRequest[] = [];
  readonly keys = new Map<string, FakeKey>();
  /** Answer this status instead when the predicate matches (e.g. to make a create fail). */
  failWith: { when: (r: RecordedRequest) => boolean; status: number } | null = null;
  /** Runs before a request is answered, e.g. to let a concurrent change land in between. */
  onRequest: ((r: RecordedRequest) => Promise<void>) | null = null;
  private counter = 0;

  readonly fetch = async (input: string, init: RequestInit): Promise<Response> => {
    const url = new URL(input);
    const path = url.pathname.replace(/^\/api\/v1/, '');
    const request: RecordedRequest = {
      method: init.method ?? 'GET',
      path,
      auth: new Headers(init.headers).get('Authorization'),
      body: typeof init.body === 'string' ? JSON.parse(init.body) : null,
    };
    this.requests.push(request);
    if (this.onRequest) await this.onRequest(request);
    if (this.failWith?.when(request)) return Response.json({ error: { code: this.failWith.status } }, { status: this.failWith.status });
    const keyMatch = path.match(/^\/keys\/([^/]+)$/);
    if (request.method === 'POST' && path === '/keys') {
      const body = request.body as { name: string; limit: number | null; limit_reset: string | null };
      const hash = `hash${++this.counter}`;
      this.keys.set(hash, { name: body.name, limit: body.limit, limit_reset: body.limit_reset, usage: 0, guardrail: null });
      return Response.json({ data: { hash, name: body.name, limit: body.limit, limit_reset: body.limit_reset }, key: `sk-or-v1-fake${this.counter}` }, { status: 201 });
    }
    const guardrailMatch = path.match(/^\/guardrails\/([^/]+)\/assignments\/keys$/);
    if (request.method === 'POST' && guardrailMatch) {
      const hashes = (request.body as { key_hashes: string[] }).key_hashes;
      if (hashes.some((h) => !this.keys.has(h))) return Response.json({ error: 'unknown key' }, { status: 400 });
      for (const h of hashes) this.keys.get(h)!.guardrail = decodeURIComponent(guardrailMatch[1]!);
      return Response.json({ assigned_count: hashes.length });
    }
    if (keyMatch) {
      const hash = decodeURIComponent(keyMatch[1]!);
      const key = this.keys.get(hash);
      if (!key) return Response.json({ error: 'not found' }, { status: 404 });
      if (request.method === 'GET') {
        const remaining = key.limit === null ? null : Math.max(0, key.limit - key.usage);
        return Response.json({ data: { hash, name: key.name, limit: key.limit, limit_remaining: remaining, limit_reset: key.limit_reset, usage: key.usage } });
      }
      if (request.method === 'PATCH') {
        const body = request.body as { limit?: number | null; limit_reset?: string | null };
        if ('limit' in body) key.limit = body.limit ?? null;
        if ('limit_reset' in body) key.limit_reset = body.limit_reset ?? null;
        return Response.json({ data: { hash, ...key } });
      }
      if (request.method === 'DELETE') {
        this.keys.delete(hash);
        return Response.json({ deleted: true, propagation_seconds: 300 });
      }
    }
    return Response.json({ error: 'unexpected' }, { status: 500 });
  };

  count(method: string, pathPattern: RegExp): number {
    return this.requests.filter((r) => r.method === method && pathPattern.test(r.path)).length;
  }
}

export class FakeAppAttest implements AppAttestVerifier {
  verdict: Verdict = { ok: true };
  readonly seen: string[] = [];
  async verify(attestation: { keyId: string }): Promise<Verdict> {
    this.seen.push(attestation.keyId);
    return this.verdict;
  }
}

export class FakePlayIntegrity implements PlayIntegrityVerifier {
  /** The nonce a valid token carries; null makes the token invalid. */
  nonce: string | null = null;
  unavailable = false;
  async verify(): Promise<{ ok: true; nonce: string } | { ok: false; reason: 'invalid' | 'unavailable' }> {
    if (this.unavailable) return { ok: false, reason: 'unavailable' };
    return this.nonce === null ? { ok: false, reason: 'invalid' } : { ok: true, nonce: this.nonce };
  }
}

/** Signed transactions and notifications by their text; anything else is a forgery. */
export class FakeAppStore implements AppStoreVerifier {
  readonly transactions = new Map<string, StoreTransaction>();
  readonly notifications = new Map<string, AppleNotification>();
  unavailable = false;
  async transaction(signed: string): Promise<StoreVerdict<StoreTransaction>> {
    if (this.unavailable) return { ok: false, reason: 'unavailable' };
    const value = this.transactions.get(signed);
    return value === undefined ? { ok: false, reason: 'invalid' } : { ok: true, value };
  }
  async notification(signed: string): Promise<StoreVerdict<AppleNotification>> {
    if (this.unavailable) return { ok: false, reason: 'unavailable' };
    const value = this.notifications.get(signed);
    return value === undefined ? { ok: false, reason: 'invalid' } : { ok: true, value };
  }
}

/** Google's subscription state by purchase token; an unknown token is a forgery. */
export class FakeGooglePlay implements GooglePlayVerifier {
  readonly subscriptions = new Map<string, StoreTransaction>();
  async subscription(token: string): Promise<StoreVerdict<StoreTransaction>> {
    const value = this.subscriptions.get(token);
    return value === undefined ? { ok: false, reason: 'invalid' } : { ok: true, value };
  }
}

export class FakePush implements PushAuthenticator {
  /** The only Authorization header accepted. */
  accepted = 'Bearer good-oidc-token';
  async verify(authorization: string | null): Promise<Verdict> {
    return authorization === this.accepted ? { ok: true } : { ok: false, reason: 'invalid' };
  }
}

export class TestClock {
  current = new Date('2027-01-15T10:00:00Z');
  now(): Date {
    return new Date(this.current);
  }
}

export interface Harness {
  app: ReturnType<typeof createApp>;
  deps: Deps;
  openRouter: FakeOpenRouter;
  appStore: FakeAppStore;
  googlePlay: FakeGooglePlay;
  push: FakePush;
  purchases: PurchaseConfig;
  appAttest: FakeAppAttest;
  playIntegrity: FakePlayIntegrity;
  clock: TestClock;
  limits: Limits;
  secrets: PepperedSecrets;
  allowed: { value: boolean };
}

export const ANDROID_PACKAGE = 'app.kritzeltheater.kritzel_theater';

export function harness(overrides: Partial<Limits> = {}, purchaseOverrides: Partial<PurchaseConfig> = {}): Harness {
  const openRouter = new FakeOpenRouter();
  const appStore = new FakeAppStore();
  const googlePlay = new FakeGooglePlay();
  const push = new FakePush();
  const purchases: PurchaseConfig = {
    mode: 'production',
    productId: 'kritzel_ai_monthly',
    allowanceUsd: 1.08,
    sandboxAllowanceUsd: 0.01,
    ...purchaseOverrides,
  };
  const appAttest = new FakeAppAttest();
  const playIntegrity = new FakePlayIntegrity();
  const clock = new TestClock();
  const limits: Limits = { starterEnabled: true, starterUsd: 0.05, maxNewKeysPerDay: 200, maxRotationsPerMonth: 1, ...overrides };
  const secrets = new PepperedSecrets(PEPPER);
  const allowed = { value: true };
  const deps: Deps = {
    store: new D1Store(env.DB),
    provisioner: new OpenRouterProvisioner(
      { apiBase: 'https://openrouter.test/api/v1', managementKey: 'mgmt-test', guardrailId: GUARDRAIL },
      openRouter.fetch,
    ),
    appAttest,
    playIntegrity,
    secrets,
    clock,
    limits,
    allow: async () => allowed.value,
    purchases,
    appStore,
    googlePlay,
    push,
    androidPackage: ANDROID_PACKAGE,
  };
  return {
    app: createApp(() => deps),
    deps,
    openRouter,
    appStore,
    googlePlay,
    push,
    purchases,
    appAttest,
    playIntegrity,
    clock,
    limits,
    secrets,
    allowed,
  };
}

/** Adds an invite code the way scripts/make_invites.ts's SQL does. */
export async function addInvite(
  code: string,
  options: { allowanceUsd?: number; monthly?: boolean; maxUses?: number; uses?: number; expiresDay?: string } = {},
): Promise<void> {
  const secrets = new PepperedSecrets(PEPPER);
  await env.DB.prepare('INSERT INTO invites (code_hash, allowance_usd, monthly, max_uses, uses, expires_day) VALUES (?, ?, ?, ?, ?, ?)')
    .bind(
      await secrets.hash('invite', normalizeInviteCode(code)),
      options.allowanceUsd ?? 1,
      options.monthly === false ? 0 : 1,
      options.maxUses ?? 3,
      options.uses ?? 0,
      options.expiresDay ?? '2027-03-31',
    )
    .run();
}

export async function post(app: Harness['app'], path: string, body: unknown, secret?: string): Promise<Response> {
  return app.request(path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(secret === undefined ? {} : { Authorization: `Bearer ${secret}` }) },
    body: JSON.stringify(body),
  });
}
