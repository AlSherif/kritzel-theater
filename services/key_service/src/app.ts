// SPDX-License-Identifier: AGPL-3.0-or-later
// The key service's HTTP API v1 (Hono with zod-openapi): the routes are the contract, openapi.json is generated from
// them (scripts/spec.ts) and the app's client from that (plan kritzel-ai-provider). Ports come in through `resolve`, so
// tests wire fakes and src/index.ts wires the real adapters from the Worker's env.
import { OpenAPIHono, createRoute, z } from '@hono/zod-openapi';
import type { Context } from 'hono';
import { bodyLimit } from 'hono/body-limit';
import { routePath } from 'hono/route';
import { redeemInvite } from './domain/redeem_invite_use_case.ts';
import type { RedeemError } from './domain/redeem_invite_use_case.ts';
import { registerInstall } from './domain/register_install_use_case.ts';
import type { RegisterError, RegisterPorts } from './domain/register_install_use_case.ts';
import { logRequest } from './log.ts';
import { Unavailable } from './ports.ts';
import { VERSION } from './version.ts';

export interface Deps extends RegisterPorts {
  /** The short-term per-connection limit; false answers 429. */
  allow(request: Request): Promise<boolean>;
}

export type Resolve<E extends object> = (env: E) => Deps | Promise<Deps>;

/** How long an App Attest or Play Integrity challenge stays valid (seconds). */
export const CHALLENGE_SECONDS = 300;

const ErrorBody = z
  .object({
    error: z.string().openapi({
      description:
        'A stable error code. Known codes: invalid_request, too_large, unauthorized, attestation_required, ' +
        'attestation_invalid, install_secret_mismatch, install_busy, invite_unknown, invite_expired, invite_used_up, ' +
        'allowance_spent, daily_cap, rotation_cap, rate_limited, unavailable, not_found, internal. Clients treat unknown ' +
        'codes by status.',
      example: 'invite_used_up',
    }),
  })
  .openapi('Error');

const Allowance = z
  .object({
    kind: z.enum(['invite', 'starter']),
    limitUsd: z.number().openapi({ description: "The key's limit in USD.", example: 1 }),
    resets: z.enum(['monthly', 'never']).openapi({ description: 'monthly: on the 1st (UTC); never: a one-off amount.' }),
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
    403: failure('No invite code and no valid attestation (attestation_required, attestation_invalid).'),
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
    409: failure('A rotation or another redemption of the install came first (install_busy: ask again).'),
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

const STATUS: Record<RegisterError | RedeemError, 401 | 403 | 409 | 410 | 429> = {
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

  app.openAPIRegistry.registerComponent('securitySchemes', 'installSecret', {
    type: 'http',
    scheme: 'bearer',
    description: 'The install secret from the registration.',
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
    return c.json({ openRouterKey: result.openRouterKey, installSecret: result.installSecret, allowance: result.allowance }, 201);
  });

  app.openapi(inviteRoute, async (c) => {
    const result = await redeemInvite(c.get('deps'), {
      installId: c.req.valid('param').installId,
      presentedSecret: bearer(c.req.header('Authorization')),
      inviteCode: c.req.valid('json').inviteCode,
    });
    if (!result.ok) return c.json({ error: result.error }, STATUS[result.error] as 401 | 409 | 410);
    return c.json({ allowance: result.allowance }, 200);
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
