// SPDX-License-Identifier: AGPL-3.0-or-later
// The Worker: the routes of src/app.ts wired to the real adapters from the env (wrangler.toml's vars and the host's
// secrets). Missing secrets fail closed: every route except /v1/health answers 503.
import { AppleAppAttestVerifier } from './adapters/app_attest.ts';
import { D1Store } from './adapters/d1.ts';
import { OpenRouterProvisioner } from './adapters/openrouter.ts';
import { GooglePlayIntegrityVerifier } from './adapters/play_integrity.ts';
import { PepperedSecrets } from './adapters/secrets.ts';
import { createApp } from './app.ts';
import type { Deps } from './app.ts';
import { Unavailable } from './ports.ts';

export interface Env {
  DB: D1Database;
  RATE_LIMITER?: RateLimit;
  STARTER_USD: string;
  MAX_NEW_KEYS_PER_DAY: string;
  MAX_ROTATIONS_PER_MONTH: string;
  APP_ID: string;
  APP_ATTEST_ENV: string;
  APP_ATTEST_ROOT_CA: string;
  ANDROID_PACKAGE: string;
  OPENROUTER_API: string;
  // Secrets (`wrangler secret put`), never in the repository.
  OPENROUTER_MANAGEMENT_KEY?: string;
  GUARDRAIL_ID?: string;
  INSTALL_PEPPER?: string;
  GOOGLE_SERVICE_ACCOUNT_JSON?: string;
}

function number(value: string, name: string, min = 0): number {
  const parsed = Number(value);
  if (value.trim() === '' || !Number.isFinite(parsed) || parsed < min) throw new Unavailable(`config ${name}`);
  return parsed;
}

function serviceAccount(json: string | undefined): { client_email: string; private_key: string } | null {
  if (json === undefined || json.trim() === '') return null;
  const parsed = JSON.parse(json) as { client_email?: unknown; private_key?: unknown };
  if (typeof parsed.client_email !== 'string' || typeof parsed.private_key !== 'string') throw new Unavailable('config GOOGLE_SERVICE_ACCOUNT_JSON');
  return { client_email: parsed.client_email, private_key: parsed.private_key };
}

export function depsFromEnv(env: Env): Deps {
  let secrets: PepperedSecrets;
  let provisioner: OpenRouterProvisioner;
  try {
    secrets = new PepperedSecrets(env.INSTALL_PEPPER ?? '');
    provisioner = new OpenRouterProvisioner({
      apiBase: env.OPENROUTER_API,
      managementKey: env.OPENROUTER_MANAGEMENT_KEY ?? '',
      guardrailId: env.GUARDRAIL_ID ?? '',
    });
  } catch (error) {
    throw new Unavailable('config', { cause: error });
  }
  const clock = { now: () => new Date() };
  return {
    store: new D1Store(env.DB),
    provisioner,
    appAttest: new AppleAppAttestVerifier({
      appId: env.APP_ID,
      environment: env.APP_ATTEST_ENV === 'development' ? 'development' : 'production',
      rootPem: env.APP_ATTEST_ROOT_CA,
    }),
    playIntegrity: new GooglePlayIntegrityVerifier({
      packageName: env.ANDROID_PACKAGE,
      serviceAccount: serviceAccount(env.GOOGLE_SERVICE_ACCOUNT_JSON),
    }),
    secrets,
    clock,
    limits: {
      // A key with limit 0 is never made: the starter must be above 0.
      starterUsd: number(env.STARTER_USD, 'STARTER_USD', 0.000001),
      maxNewKeysPerDay: number(env.MAX_NEW_KEYS_PER_DAY, 'MAX_NEW_KEYS_PER_DAY'),
      maxRotationsPerMonth: number(env.MAX_ROTATIONS_PER_MONTH, 'MAX_ROTATIONS_PER_MONTH'),
    },
    // The connection address is hashed with the pepper and handed only to the in-memory rate limiter; it is never
    // stored or logged.
    allow: async (request) => {
      if (env.RATE_LIMITER === undefined) return true;
      const key = await secrets.hash('rate', request.headers.get('cf-connecting-ip') ?? '');
      return (await env.RATE_LIMITER.limit({ key })).success;
    },
  };
}

export default createApp<Env>(depsFromEnv);
