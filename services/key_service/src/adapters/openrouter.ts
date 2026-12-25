// SPDX-License-Identifier: AGPL-3.0-or-later
// The KeyProvisioner port on OpenRouter's management API (request shapes from its API reference, read 2026-12-25:
// POST/GET/PATCH/DELETE /api/v1/keys[/{hash}], POST /api/v1/guardrails/{id}/assignments/keys). The management key
// can't call models; it only makes, changes and deletes keys. Never called in tests (a fake fetch records the shapes).
import type { Reset } from '../domain/rules.ts';
import { Unavailable } from '../ports.ts';
import type { KeyProvisioner } from '../ports.ts';

export interface OpenRouterConfig {
  apiBase: string;
  managementKey: string;
  guardrailId: string;
  /** Milliseconds per request. */
  timeoutMs?: number;
}

type Fetch = (input: string, init: RequestInit) => Promise<Response>;

function limitReset(reset: Reset): 'monthly' | null {
  return reset === 'monthly' ? 'monthly' : null;
}

export class OpenRouterProvisioner implements KeyProvisioner {
  private readonly config: OpenRouterConfig;
  private readonly fetchFn: Fetch;

  constructor(config: OpenRouterConfig, fetchFn: Fetch = (input, init) => fetch(input, init)) {
    if (config.managementKey === '' || config.guardrailId === '') throw new Error('OpenRouter is not configured');
    this.config = config;
    this.fetchFn = fetchFn;
  }

  async create(request: { name: string; limitUsd: number; reset: Reset }): Promise<{ key: string; hash: string }> {
    const response = await this.call('POST', '/keys', {
      name: request.name,
      limit: request.limitUsd,
      limit_reset: limitReset(request.reset),
      include_byok_in_limit: false,
    });
    if (response.status !== 201 && response.status !== 200) throw new Unavailable(`OpenRouter create (${response.status})`);
    const body = (await response.json()) as { key?: unknown; data?: { hash?: unknown } };
    if (typeof body.key !== 'string' || typeof body.data?.hash !== 'string') throw new Unavailable('OpenRouter create (shape)');
    const created = { key: body.key, hash: body.data.hash };
    try {
      const assigned = await this.call('POST', `/guardrails/${encodeURIComponent(this.config.guardrailId)}/assignments/keys`, {
        key_hashes: [created.hash],
      });
      if (!assigned.ok) throw new Unavailable(`OpenRouter guardrail (${assigned.status})`);
    } catch (error) {
      // A key without the guardrail must not stay behind.
      await this.delete(created.hash).catch(() => {});
      throw error instanceof Unavailable ? error : new Unavailable('OpenRouter guardrail', { cause: error });
    }
    return created;
  }

  async limitOf(hash: string): Promise<{ limitUsd: number; remainingUsd: number; usageUsd: number; reset: Reset } | null> {
    const response = await this.call('GET', `/keys/${encodeURIComponent(hash)}`);
    if (response.status === 404) return null;
    if (!response.ok) throw new Unavailable(`OpenRouter key (${response.status})`);
    const body = (await response.json()) as {
      data?: { limit?: unknown; limit_remaining?: unknown; limit_reset?: unknown; usage?: unknown };
    };
    const { limit, limit_remaining: remaining, limit_reset: reset, usage } = body.data ?? {};
    // Every key this service makes has a limit; a key without one is not ours to raise.
    if (typeof limit !== 'number' || typeof remaining !== 'number') throw new Unavailable('OpenRouter key (shape)');
    // `usage` is the key's total spend (USD, all time); the subscription's limit math and the clean-up read it.
    if (typeof usage !== 'number') throw new Unavailable('OpenRouter key (shape)');
    return { limitUsd: limit, remainingUsd: remaining, usageUsd: usage, reset: reset === 'monthly' ? 'monthly' : 'never' };
  }

  async setLimit(hash: string, limit: { limitUsd: number; reset: Reset }): Promise<void> {
    const response = await this.call('PATCH', `/keys/${encodeURIComponent(hash)}`, {
      limit: limit.limitUsd,
      limit_reset: limitReset(limit.reset),
    });
    if (!response.ok) throw new Unavailable(`OpenRouter update (${response.status})`);
  }

  async delete(hash: string): Promise<void> {
    const response = await this.call('DELETE', `/keys/${encodeURIComponent(hash)}`);
    if (!response.ok && response.status !== 404) throw new Unavailable(`OpenRouter delete (${response.status})`);
  }

  private async call(method: string, path: string, body?: unknown): Promise<Response> {
    try {
      return await this.fetchFn(`${this.config.apiBase}${path}`, {
        method,
        headers: {
          Authorization: `Bearer ${this.config.managementKey}`,
          ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
        },
        ...(body === undefined ? {} : { body: JSON.stringify(body) }),
        signal: AbortSignal.timeout(this.config.timeoutMs ?? 10_000),
      });
    } catch (error) {
      throw new Unavailable('OpenRouter', { cause: error });
    }
  }
}
