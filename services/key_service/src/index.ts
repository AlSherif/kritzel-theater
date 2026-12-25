// SPDX-License-Identifier: AGPL-3.0-or-later
// The Worker: the routes of src/app.ts wired to the real adapters from the env (wrangler.toml's vars and the host's
// secrets), and the daily clean-up of unused keys (the cron trigger in wrangler.toml). Missing secrets fail closed:
// every route except /v1/health answers 503 and the clean-up does nothing.
import { AppleAppAttestVerifier } from './adapters/app_attest.ts';
import { AppleStoreVerifier } from './adapters/apple_store.ts';
import { D1Store } from './adapters/d1.ts';
import { GooglePlayApi, PubSubPushAuthenticator } from './adapters/google_play.ts';
import { OpenRouterProvisioner } from './adapters/openrouter.ts';
import { GooglePlayIntegrityVerifier } from './adapters/play_integrity.ts';
import { PepperedSecrets } from './adapters/secrets.ts';
import { createApp } from './app.ts';
import type { Deps } from './app.ts';
import type { PurchasesMode } from './domain/allowance.ts';
import { cleanUpUnusedKeys, refillHeldKeys } from './domain/release_key_use_case.ts';
import { Unavailable } from './ports.ts';

export interface Env {
  DB: D1Database;
  RATE_LIMITER?: RateLimit;
  STARTER_ENABLED: string;
  STARTER_USD: string;
  MAX_NEW_KEYS_PER_DAY: string;
  MAX_ROTATIONS_PER_MONTH: string;
  APP_ID: string;
  APP_ATTEST_ENV: string;
  APP_ATTEST_ROOT_CA: string;
  ANDROID_PACKAGE: string;
  OPENROUTER_API: string;
  PURCHASES_MODE: string;
  PRODUCT_ID: string;
  ALLOWANCE_USD: string;
  SANDBOX_ALLOWANCE_USD: string;
  APP_BUNDLE_ID: string;
  APPLE_ROOT_CA: string;
  PUBSUB_AUDIENCE: string;
  PUBSUB_SERVICE_ACCOUNT: string;
  UNUSED_KEY_DAYS: string;
  CLEANUP_BATCH: string;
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
  const account = serviceAccount(env.GOOGLE_SERVICE_ACCOUNT_JSON);
  const starterEnabled = env.STARTER_ENABLED === 'true';
  const mode: PurchasesMode = env.PURCHASES_MODE === 'production' || env.PURCHASES_MODE === 'sandbox' ? env.PURCHASES_MODE : 'off';
  return {
    store: new D1Store(env.DB),
    provisioner,
    appAttest: new AppleAppAttestVerifier({
      appId: env.APP_ID,
      environment: env.APP_ATTEST_ENV === 'development' ? 'development' : 'production',
      rootPem: env.APP_ATTEST_ROOT_CA,
    }),
    playIntegrity: new GooglePlayIntegrityVerifier({ packageName: env.ANDROID_PACKAGE, serviceAccount: account }),
    appStore: new AppleStoreVerifier({ bundleId: env.APP_BUNDLE_ID, rootPem: env.APPLE_ROOT_CA }),
    googlePlay: new GooglePlayApi({ packageName: env.ANDROID_PACKAGE, serviceAccount: account }),
    push: new PubSubPushAuthenticator({ audience: env.PUBSUB_AUDIENCE, serviceAccountEmail: env.PUBSUB_SERVICE_ACCOUNT }),
    androidPackage: env.ANDROID_PACKAGE,
    purchases: {
      mode,
      productId: env.PRODUCT_ID,
      // A paid period never makes a key with limit 0; a sandbox period may be tiny but not 0 either.
      allowanceUsd: number(env.ALLOWANCE_USD, 'ALLOWANCE_USD', 0.000001),
      sandboxAllowanceUsd: number(env.SANDBOX_ALLOWANCE_USD, 'SANDBOX_ALLOWANCE_USD', 0.000001),
    },
    secrets,
    clock,
    limits: {
      starterEnabled,
      // A key with limit 0 is never made: the starter must be above 0. Read also while new starters are off, so an
      // install that got the starter earlier keeps what is left of it on a rotation or a reconnect.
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

const app = createApp<Env>(depsFromEnv);

export default {
  fetch: app.fetch,
  /** The daily clean-up (wrangler.toml `[triggers]`): deletes keys whose usage stayed the same for UNUSED_KEY_DAYS. */
  async scheduled(_controller: ScheduledController, env: Env, ctx: ExecutionContext): Promise<void> {
    let deps: Deps;
    let config: { unusedDays: number; batch: number };
    try {
      deps = depsFromEnv(env);
      config = { unusedDays: number(env.UNUSED_KEY_DAYS, 'UNUSED_KEY_DAYS', 1), batch: number(env.CLEANUP_BATCH, 'CLEANUP_BATCH', 1) };
    } catch {
      return; // not configured: nothing to clean up
    }
    ctx.waitUntil(
      refillHeldKeys(deps, config.batch)
        .catch(() => undefined)
        .then(() => cleanUpUnusedKeys(deps, config))
        .then(() => undefined),
    );
  },
} satisfies ExportedHandler<Env>;
