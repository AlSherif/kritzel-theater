// SPDX-License-Identifier: AGPL-3.0-or-later
// The key service's HTTP API v1 (Hono with zod-openapi): the routes are the contract, openapi.json is generated from
// them (scripts/spec.ts) and the app's client from that (plan kritzel-ai-provider). Ports come in through `resolve`, so
// tests wire fakes and src/index.ts wires the real adapters from the Worker's env.
import { OpenAPIHono, createRoute, z } from '@hono/zod-openapi';
import type { Context } from 'hono';
import { bodyLimit } from 'hono/body-limit';
import { routePath } from 'hono/route';
import type { PurchaseConfig } from './domain/allowance.ts';
import { applyAppleNotification, applyGoogleNotification, confirmPurchase } from './domain/purchase_use_case.ts';
import type { GoogleNotification, NotificationResult, PurchaseError } from './domain/purchase_use_case.ts';
import { redeemInvite } from './domain/redeem_invite_use_case.ts';
import type { RedeemError } from './domain/redeem_invite_use_case.ts';
import { registerInstall } from './domain/register_install_use_case.ts';
import type { RegisterError, RegisterPorts } from './domain/register_install_use_case.ts';
import { deleteKey } from './domain/release_key_use_case.ts';
import type { Allowance as DomainAllowance } from './domain/rules.ts';
import { fromBase64 } from './adapters/bytes.ts';
import { logRequest } from './log.ts';
import { Unavailable } from './ports.ts';
import type { AppStoreVerifier, GooglePlayVerifier, PushAuthenticator } from './ports.ts';
import { VERSION } from './version.ts';

export interface Deps extends RegisterPorts {
  /** The short-term per-connection limit; false answers 429. */
  allow(request: Request): Promise<boolean>;
  purchases: PurchaseConfig;
  appStore: AppStoreVerifier;
  googlePlay: GooglePlayVerifier;
  /** The OIDC token of Google Play's Pub/Sub push. */
  push: PushAuthenticator;
  /** The Android package of the `play` flavour (Google's notifications name it). */
  androidPackage: string;
}

export type Resolve<E extends object> = (env: E) => Deps | Promise<Deps>;

/** How long an App Attest or Play Integrity challenge stays valid (seconds). */
export const CHALLENGE_SECONDS = 300;

const ErrorBody = z
  .object({
    error: z.string().openapi({
      description:
        'A stable error code. Known codes: invalid_request, too_large, unauthorized, invite_required, ' +
        'attestation_required, attestation_invalid, install_secret_mismatch, install_busy, no_key, invite_unknown, ' +
        'invite_expired, invite_used_up, allowance_spent, daily_cap, rotation_cap, rate_limited, purchase_invalid, ' +
        'purchase_not_accepted, purchase_inactive, unavailable, not_found, internal. Clients treat unknown codes by status.',
      example: 'invite_used_up',
    }),
  })
  .openapi('Error');

const Allowance = z
  .object({
    kind: z.enum(['invite', 'starter', 'subscription']).openapi({ description: 'Clients keep a kind they don\'t know.' }),
    limitUsd: z.number().openapi({ description: "The allowance in USD (a subscription's: per period).", example: 1 }),
    resets: z.enum(['monthly', 'never', 'period']).openapi({
      description: "monthly: on the 1st (UTC); never: a one-off amount; period: with each period of the store subscription.",
    }),
    periodEnd: z.string().optional().openapi({ description: "The subscription period's last day, YYYY-MM-DD (UTC); only for `period`.", example: '2027-02-14' }),
  })
  .openapi('Allowance');

const Attestation = z
  .discriminatedUnion('kind', [
    z
      .object({
        kind: z.literal('appAttest'),
        keyId: z.string().min(1).max(128).openapi({ description: "App Attest key id (base64)." }),
        attestationObject: z.string().min(1).max(16384).openapi({ description: 'CBOR attestation object (base64).' }),
        challenge: z.string().min(1).max(128).openapi({ description: 'A challenge from GET /v1/challenge; clientDataHash = SHA-256 of its UTF-8 bytes.' }),
      })
      .openapi('AppAttestAttestation'),
    z
      .object({
        kind: z.literal('playIntegrity'),
        token: z.string().min(1).max(8192).openapi({ description: 'A Play Integrity token whose nonce is a challenge from GET /v1/challenge.' }),
      })
      .openapi('PlayIntegrityAttestation'),
    z.object({ kind: z.literal('none') }).openapi('NoAttestation'),
  ])
  .openapi('Attestation');

const RegisterRequest = z
  .object({
    installId: z.uuid().openapi({ description: "The app's random install id (no personal data)." }),
    platform: z.enum(['ios', 'android']),
    attestation: Attestation,
    inviteCode: z.string().max(64).optional().openapi({ description: 'A beta invite code; case, spaces and dashes are ignored.' }),
  })
  .openapi('RegisterRequest');

const RegisterResponse = z
  .object({
    openRouterKey: z.string().openapi({ description: "The install's OpenRouter key, returned only here." }),
    installSecret: z.string().openapi({ description: 'Authenticates later calls (Authorization: Bearer); unchanged on a rotation.' }),
    allowance: Allowance,
  })
  .openapi('RegisterResponse');

const optionalSecret: Record<string, string[]>[] = [{}, { installSecret: [] }];

const failure = (description: string) => ({ description, content: { 'application/json': { schema: ErrorBody } } });

const registerRoute = createRoute({
  method: 'post',
  path: '/v1/installs',
  operationId: 'registerInstall',
  summary: 'Register an install, or rotate its key',
  description:
    'A new install gets an OpenRouter key for an invite code or, without one, a verified attestation (the starter). ' +
    'A known install that sends its install secret as a bearer token gets a new key; the old one is deleted.',
  // No secret for a new install, the install secret for a rotation.
  security: optionalSecret,
  request: { body: { required: true, content: { 'application/json': { schema: RegisterRequest } } } },
  responses: {
    201: { description: 'Registered (or rotated).', content: { 'application/json': { schema: RegisterResponse } } },
    400: failure('Invalid request.'),
    403: failure(
      'No invite code and no valid attestation (attestation_required, attestation_invalid), or no invite code while ' +
        'the starter is off (invite_required: the invite-only beta).',
    ),
    409: failure(
      'The install is known and the secret is missing or wrong (install_secret_mismatch), or another rotation or ' +
        'redemption of it came first (install_busy: ask again).',
    ),
    410: failure('The invite code is unknown, used up or expired, or a one-off allowance is spent (allowance_spent).'),
    413: failure('Request too large.'),
    429: failure('A cap was reached (daily_cap, rotation_cap, rate_limited).'),
    503: failure('OpenRouter or another outside system is unreachable; nothing was stored.'),
  },
});

const inviteRoute = createRoute({
  method: 'post',
  path: '/v1/installs/{installId}/invite',
  operationId: 'redeemInvite',
  summary: 'Redeem an invite code for a registered install',
  description:
    'Only a code that makes the allowance better is used (monthly beats one-off, then the larger amount); otherwise ' +
    'the answer is the current allowance and the code stays unused.',
  security: [{ installSecret: [] }],
  request: {
    params: z.object({ installId: z.uuid().openapi({ param: { name: 'installId', in: 'path' } }) }),
    body: {
      required: true,
      content: { 'application/json': { schema: z.object({ inviteCode: z.string().min(1).max(64) }).openapi('InviteRequest') } },
    },
  },
  responses: {
    200: {
      description: "The install's allowance after redeeming the code.",
      content: { 'application/json': { schema: z.object({ allowance: Allowance }).openapi('InviteResponse') } },
    },
    400: failure('Invalid request.'),
    401: failure('Unknown install or wrong install secret.'),
    409: failure(
      'A rotation or another redemption of the install came first (install_busy: ask again), or the install has no key ' +
        '(no_key: set it up again first).',
    ),
    410: failure('The invite code is unknown, used up or expired.'),
    413: failure('Request too large.'),
    429: failure('Too many requests (rate_limited).'),
    503: failure('OpenRouter is unreachable; nothing changed.'),
  },
});

const challengeRoute = createRoute({
  method: 'get',
  path: '/v1/challenge',
  operationId: 'getChallenge',
  summary: 'A one-time challenge for App Attest or Play Integrity (valid 5 minutes)',
  responses: {
    200: {
      description: 'A fresh challenge.',
      content: { 'application/json': { schema: z.object({ challenge: z.string() }).openapi('ChallengeResponse') } },
    },
    429: failure('Too many requests (rate_limited).'),
    503: failure('Storage unavailable.'),
  },
});

const healthRoute = createRoute({
  method: 'get',
  path: '/v1/health',
  operationId: 'getHealth',
  summary: 'Liveness',
  responses: {
    200: {
      description: 'The service answers.',
      content: {
        'application/json': { schema: z.object({ ok: z.literal(true), version: z.string() }).openapi('HealthResponse') },
      },
    },
  },
});

const deleteKeyRoute = createRoute({
  method: 'delete',
  path: '/v1/installs/{installId}/key',
  operationId: 'deleteKey',
  summary: "Delete an install's key, keeping what is left of its allowance",
  description:
    "The app's \"Disconnect Kritzel AI\". The key is deleted at OpenRouter; what was left of the allowance is kept for " +
    'the current period (a subscription\'s period, the month of a monthly invite; a one-off amount until spent), so a ' +
    'later registration with the install secret gets a key limited to it. A key-less install answers 200 as well. It ' +
    "doesn't cancel a store subscription (only the store can).",
  security: [{ installSecret: [] }],
  request: { params: z.object({ installId: z.uuid().openapi({ param: { name: 'installId', in: 'path' } }) }) },
  responses: {
    200: {
      description: 'The key is deleted (or there was none).',
      content: { 'application/json': { schema: z.object({ deleted: z.literal(true) }).openapi('DeleteKeyResponse') } },
    },
    401: failure('Unknown install or wrong install secret.'),
    409: failure('A rotation, redemption or purchase of the install came first (install_busy: ask again).'),
    429: failure('Too many requests (rate_limited).'),
    503: failure('OpenRouter is unreachable; the key stays.'),
  },
});

const PurchaseRequest = z
  .object({
    installId: z.uuid(),
    store: z.enum(['appStore', 'googlePlay']),
    signedTransaction: z
      .string()
      .min(1)
      .max(16384)
      .optional()
      .openapi({ description: "appStore: StoreKit 2's signed transaction (JWS) of the subscription." }),
    purchaseToken: z.string().min(1).max(4096).optional().openapi({ description: "googlePlay: the subscription's purchase token." }),
  })
  .refine((r) => (r.store === 'appStore' ? r.signedTransaction !== undefined : r.purchaseToken !== undefined))
  .openapi('PurchaseRequest');

const purchaseRoute = createRoute({
  method: 'post',
  path: '/v1/purchases',
  operationId: 'confirmPurchase',
  summary: 'Confirm a store subscription purchase or restore for an install',
  description:
    "The service verifies the purchase with the store (Apple's signed transaction, Google's subscription state) and " +
    "raises the install's key to its usage plus the period's allowance, once per period (idempotent); a restore on " +
    'another install moves what is left of the period there. The app finishes (iOS) or acknowledges (Google Play) the ' +
    'purchase only after a 200. Answers 404 while purchases are off.',
  security: [{ installSecret: [] }],
  request: { body: { required: true, content: { 'application/json': { schema: PurchaseRequest } } } },
  responses: {
    200: {
      description: "The install's allowance with the subscription.",
      content: { 'application/json': { schema: z.object({ allowance: Allowance }).openapi('PurchaseResponse') } },
    },
    400: failure('Invalid request, or the purchase failed verification (purchase_invalid).'),
    401: failure('Unknown install or wrong install secret.'),
    403: failure('Another product, or a real purchase while the service takes only sandbox ones (purchase_not_accepted).'),
    404: failure('Purchases are off (not_found).'),
    409: failure('Another change of the install came first (install_busy: ask again).'),
    410: failure('The subscription is expired, refunded or revoked (purchase_inactive).'),
    413: failure('Request too large.'),
    429: failure('Too many requests (rate_limited).'),
    503: failure('The store or OpenRouter is unreachable; nothing changed (ask again later).'),
  },
});

const acknowledged = {
  description: 'Handled, or acknowledged and ignored (a type or a subscription the service has nothing to do with).',
  content: { 'application/json': { schema: z.object({ ok: z.literal(true) }).openapi('NotificationResponse') } },
};

const appleNotificationRoute = createRoute({
  method: 'post',
  path: '/v1/notifications/apple',
  operationId: 'appleNotification',
  summary: 'App Store Server Notifications V2',
  description: "Apple's renewal, refund, revoke and expiry notices; the signed payload is verified like a transaction.",
  request: {
    body: {
      required: true,
      content: { 'application/json': { schema: z.object({ signedPayload: z.string().min(1).max(32000) }).openapi('AppleNotificationRequest') } },
    },
  },
  responses: {
    200: acknowledged,
    400: failure('Invalid request, or the payload failed verification (purchase_invalid).'),
    404: failure('Purchases are off (not_found).'),
    413: failure('Request too large.'),
    503: failure('Not handled now; Apple sends it again (unavailable, install_busy).'),
  },
});

const googleNotificationRoute = createRoute({
  method: 'post',
  path: '/v1/notifications/google',
  operationId: 'googleNotification',
  summary: "Google Play's real-time developer notifications (Pub/Sub push)",
  description:
    "Authenticated by the push's OIDC token (audience PUBSUB_AUDIENCE). The message names the purchase token; the " +
    'subscription state is read from the Play Developer API.',
  security: [{ pubSubOidc: [] }],
  request: {
    body: {
      required: true,
      content: {
        'application/json': {
          schema: z
            .object({
              message: z.object({
                data: z.string().max(16384).openapi({ description: 'Base64 JSON of the DeveloperNotification.' }),
                messageId: z.string().optional(),
                publishTime: z.string().optional(),
              }),
              subscription: z.string().optional(),
            })
            .openapi('PubSubPush'),
        },
      },
    },
  },
  responses: {
    200: acknowledged,
    400: failure('Invalid request.'),
    401: failure("The push's OIDC token is missing or invalid (unauthorized)."),
    404: failure('Purchases are off (not_found).'),
    413: failure('Request too large.'),
    503: failure('Not handled now; Pub/Sub sends it again (unavailable, install_busy).'),
  },
});

const STATUS: Record<RegisterError | RedeemError | PurchaseError, 400 | 401 | 403 | 409 | 410 | 429> = {
  invite_required: 403,
  no_key: 409,
  purchase_invalid: 400,
  purchase_not_accepted: 403,
  purchase_inactive: 410,
  unauthorized: 401,
  attestation_required: 403,
  attestation_invalid: 403,
  install_secret_mismatch: 409,
  install_busy: 409,
  invite_unknown: 410,
  allowance_spent: 410,
  invite_expired: 410,
  invite_used_up: 410,
  daily_cap: 429,
  rotation_cap: 429,
};

/** The domain's allowance as the API names it (`periodEnd`, only for a subscription). */
function wire(allowance: DomainAllowance): { kind: DomainAllowance['kind']; limitUsd: number; resets: DomainAllowance['resets']; periodEnd?: string } {
  const { periodEndDay, ...rest } = allowance;
  return periodEndDay === undefined ? rest : { ...rest, periodEnd: periodEndDay };
}

function bearer(header: string | undefined): string | null {
  const match = header?.match(/^Bearer\s+(\S+)\s*$/i);
  return match ? match[1]! : null;
}

export function createApp<E extends object = object>(resolve: Resolve<E>): OpenAPIHono<{ Bindings: E; Variables: { deps: Deps } }> {
  const app = new OpenAPIHono<{ Bindings: E; Variables: { deps: Deps } }>({
    defaultHook: (result, c) => {
      if (!result.success) return c.json({ error: 'invalid_request' }, 400);
    },
  });

  app.use('*', async (c, next) => {
    const started = Date.now();
    await next();
    logRequest(routePath(c, -1), c.res.status, Date.now() - started);
    c.header('Cache-Control', 'no-store');
  });
  app.use('/v1/*', bodyLimit({ maxSize: 32 * 1024, onError: (c) => c.json({ error: 'too_large' }, 413) }));
  const withDeps = async (c: Context<{ Bindings: E; Variables: { deps: Deps } }>, next: () => Promise<void>) => {
    const deps = await resolve(c.env);
    if (!(await deps.allow(c.req.raw))) return c.json({ error: 'rate_limited' }, 429);
    c.set('deps', deps);
    await next();
  };
  app.use('/v1/installs', withDeps);
  app.use('/v1/installs/*', withDeps);
  app.use('/v1/challenge', withDeps);
  app.use('/v1/purchases', withDeps);
  // The stores' notifications are authenticated by their signatures; no per-connection limit (Apple and Google send
  // from few addresses, in bursts).
  app.use('/v1/notifications/*', async (c, next) => {
    c.set('deps', await resolve(c.env));
    await next();
  });

  app.openAPIRegistry.registerComponent('securitySchemes', 'installSecret', {
    type: 'http',
    scheme: 'bearer',
    description: 'The install secret from the registration.',
  });
  app.openAPIRegistry.registerComponent('securitySchemes', 'pubSubOidc', {
    type: 'http',
    scheme: 'bearer',
    bearerFormat: 'JWT',
    description: "Google's OIDC token of the Pub/Sub push subscription.",
  });

  app.openapi(registerRoute, async (c) => {
    const body = c.req.valid('json');
    const result = await registerInstall(c.get('deps'), {
      installId: body.installId,
      platform: body.platform,
      attestation: body.attestation,
      inviteCode: body.inviteCode,
      presentedSecret: bearer(c.req.header('Authorization')),
    });
    if (!result.ok) return c.json({ error: result.error }, STATUS[result.error] as 403 | 409 | 410 | 429);
    return c.json({ openRouterKey: result.openRouterKey, installSecret: result.installSecret, allowance: wire(result.allowance) }, 201);
  });

  app.openapi(inviteRoute, async (c) => {
    const result = await redeemInvite(c.get('deps'), {
      installId: c.req.valid('param').installId,
      presentedSecret: bearer(c.req.header('Authorization')),
      inviteCode: c.req.valid('json').inviteCode,
    });
    if (!result.ok) return c.json({ error: result.error }, STATUS[result.error] as 401 | 409 | 410);
    return c.json({ allowance: wire(result.allowance) }, 200);
  });

  app.openapi(deleteKeyRoute, async (c) => {
    const result = await deleteKey(c.get('deps'), {
      installId: c.req.valid('param').installId,
      presentedSecret: bearer(c.req.header('Authorization')),
    });
    if (!result.ok) return c.json({ error: result.error }, STATUS[result.error] as 401 | 409);
    return c.json({ deleted: true as const }, 200);
  });

  app.openapi(purchaseRoute, async (c) => {
    const deps = c.get('deps');
    if (deps.purchases.mode === 'off') return c.json({ error: 'not_found' }, 404);
    const body = c.req.valid('json');
    const result = await confirmPurchase(deps, {
      installId: body.installId,
      presentedSecret: bearer(c.req.header('Authorization')),
      ...(body.store === 'appStore'
        ? { store: 'appStore' as const, signedTransaction: body.signedTransaction! }
        : { store: 'googlePlay' as const, purchaseToken: body.purchaseToken! }),
    });
    if (!result.ok) return c.json({ error: result.error }, STATUS[result.error] as 400 | 401 | 403 | 409 | 410);
    return c.json({ allowance: wire(result.allowance) }, 200);
  });

  const notified = (c: Context, result: NotificationResult) => {
    if (result === 'invalid') return c.json({ error: 'purchase_invalid' }, 400);
    if (result === 'busy') return c.json({ error: 'install_busy' }, 503);
    return c.json({ ok: true as const }, 200);
  };

  app.openapi(appleNotificationRoute, async (c) => {
    const deps = c.get('deps');
    if (deps.purchases.mode === 'off') return c.json({ error: 'not_found' }, 404);
    return notified(c, await applyAppleNotification(deps, c.req.valid('json').signedPayload)) as never;
  });

  app.openapi(googleNotificationRoute, async (c) => {
    const deps = c.get('deps');
    if (deps.purchases.mode === 'off') return c.json({ error: 'not_found' }, 404);
    const auth = await deps.push.verify(c.req.header('Authorization') ?? null);
    if (!auth.ok) {
      if (auth.reason === 'unavailable') throw new Unavailable('push authentication');
      return c.json({ error: 'unauthorized' }, 401);
    }
    let notification: GoogleNotification;
    try {
      notification = JSON.parse(new TextDecoder().decode(fromBase64(c.req.valid('json').message.data))) as GoogleNotification;
    } catch {
      return c.json({ error: 'invalid_request' }, 400);
    }
    if (typeof notification !== 'object' || notification === null) return c.json({ error: 'invalid_request' }, 400);
    return notified(c, await applyGoogleNotification(deps, notification, deps.androidPackage)) as never;
  });

  app.openapi(challengeRoute, async (c) => {
    const { store, secrets, clock } = c.get('deps');
    const challenge = secrets.random();
    const now = Math.floor(clock.now().getTime() / 1000);
    await store.saveChallenge(challenge, now + CHALLENGE_SECONDS, now);
    return c.json({ challenge }, 200);
  });

  app.openapi(healthRoute, (c) => c.json({ ok: true as const, version: VERSION }, 200));

  app.notFound((c) => c.json({ error: 'not_found' }, 404));
  app.onError((error, c) => c.json({ error: error instanceof Unavailable ? 'unavailable' : 'internal' }, error instanceof Unavailable ? 503 : 500));
  return app;
}

/** The OpenAPI document of the routes (scripts/spec.ts writes it to openapi.json). */
export function openApiDocument(): ReturnType<OpenAPIHono['getOpenAPIDocument']> {
  return createApp(() => {
    throw new Error('the spec needs no ports');
  }).getOpenAPIDocument({
    openapi: '3.0.3',
    info: {
      title: 'Kritzel AI key service',
      version: VERSION,
      description: 'Per-install OpenRouter keys for Kritzel AI (ADR-0027). AGPL-3.0-or-later.',
      license: { name: 'AGPL-3.0-or-later', url: 'https://www.gnu.org/licenses/agpl-3.0.html' },
    },
    servers: [{ url: 'https://keys.kritzeltheater.app' }],
  });
}
