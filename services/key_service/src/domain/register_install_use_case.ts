// SPDX-License-Identifier: AGPL-3.0-or-later
// Register an install (POST /v1/installs): a new install gets an OpenRouter key for an invite code or a verified
// attestation; a known install that presents its secret gets a fresh key instead of its old one (a lost key recovers,
// never two live keys from one registration). OpenRouter is called before D1 is written; a failure after a key was
// made deletes it again and releases the reservations, so nothing half-made stays.
import { Unavailable } from '../ports.ts';
import type { AppAttestVerifier, Clock, KeyProvisioner, PlayIntegrityVerifier, Secrets, Store } from '../ports.ts';
import { currentAllowance } from './install_allowance.ts';
import {
  afterRotation,
  canReconnect,
  canRotate,
  dayOf,
  inviteAllowance,
  inviteState,
  keyName,
  monthOf,
  refillDayOf,
  registrationPath,
  restoredLimitUsd,
  rotatedLimitUsd,
  starterAllowance,
} from './rules.ts';
import type { Allowance, Install, Limits, Platform } from './rules.ts';

export type Attestation =
  | { kind: 'appAttest'; keyId: string; attestationObject: string; challenge: string }
  | { kind: 'playIntegrity'; token: string }
  | { kind: 'none' };

export interface RegisterRequest {
  installId: string;
  platform: Platform;
  attestation: Attestation;
  inviteCode?: string | undefined;
  /** The install secret from `Authorization: Bearer`, if sent. */
  presentedSecret: string | null;
}

export type RegisterError =
  | 'invite_required'
  | 'attestation_required'
  | 'attestation_invalid'
  | 'install_secret_mismatch'
  | 'invite_unknown'
  | 'invite_expired'
  | 'invite_used_up'
  | 'daily_cap'
  | 'rotation_cap'
  | 'allowance_spent'
  | 'install_busy';

export type RegisterResult =
  | { ok: true; openRouterKey: string; installSecret: string; allowance: Allowance }
  | { ok: false; error: RegisterError };

export interface RegisterPorts {
  store: Store;
  provisioner: KeyProvisioner;
  appAttest: AppAttestVerifier;
  playIntegrity: PlayIntegrityVerifier;
  secrets: Secrets;
  clock: Clock;
  limits: Limits;
}

export async function registerInstall(ports: RegisterPorts, request: RegisterRequest): Promise<RegisterResult> {
  const installHash = await ports.secrets.hash('install', request.installId);
  const known = await ports.store.findInstall(installHash);
  if (known !== null) return rotate(ports, known, request.presentedSecret);
  return registerNew(ports, installHash, request);
}

async function rotate(ports: RegisterPorts, install: Install, presentedSecret: string | null): Promise<RegisterResult> {
  const { store, provisioner, secrets, clock, limits } = ports;
  if (presentedSecret === null || !secrets.same(await secrets.hash('secret', presentedSecret), install.secretHash)) {
    return { ok: false, error: 'install_secret_mismatch' };
  }
  const now = clock.now();
  const month = monthOf(now);
  const day = dayOf(now);
  const oldKey = install.openRouterKeyHash;
  // A key-less install (after a disconnect or the clean-up) gets a key again with what it held: nothing is refilled,
  // so it may do so a few times more a month than a rotation (canReconnect); each counts on the same counter.
  if (oldKey !== null && !canRotate(install, month, limits)) return { ok: false, error: 'rotation_cap' };
  if (oldKey === null && !canReconnect(install, month, limits)) return { ok: false, error: 'rotation_cap' };
  const allowance = await currentAllowance(store, install, limits, day);
  let limitUsd = allowance.limitUsd;
  if (oldKey === null) {
    limitUsd = restoredLimitUsd(allowance, install, day);
    if (limitUsd <= 0) return { ok: false, error: 'allowance_spent' };
  } else if (allowance.resets !== 'monthly') {
    // A one-off allowance or a subscription's period carries over only what is left; with nothing left there is no
    // key to hand out.
    const old = await provisioner.limitOf(oldKey);
    limitUsd = rotatedLimitUsd(allowance, old?.remainingUsd ?? null);
    if (limitUsd <= 0) return { ok: false, error: 'allowance_spent' };
  }
  if (!(await store.reserveNewKey(day, limits.maxNewKeysPerDay))) return { ok: false, error: 'daily_cap' };

  let created: { key: string; hash: string };
  try {
    created = await provisioner.create({ name: keyName(install.installHash), limitUsd, reset: allowance.resets });
  } catch (error) {
    await bestEffort(() => store.releaseNewKey(day));
    throw error;
  }
  const undo = async () => {
    await bestEffort(() => provisioner.delete(created.hash));
    await bestEffort(() => store.releaseNewKey(day));
  };
  let saved: boolean;
  try {
    saved =
      oldKey === null
        ? await store.saveKeyRestored(
            install.installHash,
            install.version,
            created.hash,
            day,
            afterRotation(install, month),
            refillDayOf(allowance, install, day),
          )
        : await store.saveRotation(install.installHash, install.version, created.hash, afterRotation(install, month), day);
  } catch (error) {
    await undo();
    throw new Unavailable('store', { cause: error });
  }
  // Another rotation or a redemption of this install came first: its key stands, this one goes.
  if (!saved) {
    await undo();
    return { ok: false, error: 'install_busy' };
  }
  // The install now points at the new key. If deleting the old one fails, it keeps only its own limit.
  if (oldKey !== null) await bestEffort(() => provisioner.delete(oldKey));
  return { ok: true, openRouterKey: created.key, installSecret: presentedSecret, allowance };
}

async function registerNew(ports: RegisterPorts, installHash: string, request: RegisterRequest): Promise<RegisterResult> {
  const { store, provisioner, secrets, clock, limits } = ports;
  const now = clock.now();
  const day = dayOf(now);
  const path = registrationPath(request.inviteCode, request.attestation.kind, limits.starterEnabled);
  if (path.kind === 'invite_required') return { ok: false, error: 'invite_required' };
  if (path.kind === 'denied') return { ok: false, error: 'attestation_required' };

  let allowance: Allowance;
  let inviteCodeHash: string | null = null;
  let attestKeyId: string | null = null;
  if (path.kind === 'invite') {
    inviteCodeHash = await secrets.hash('invite', path.code);
    if (!(await store.reserveInviteUse(inviteCodeHash, day))) {
      const state = inviteState(await store.findInvite(inviteCodeHash), day);
      return { ok: false, error: state === 'expired' ? 'invite_expired' : state === 'used_up' ? 'invite_used_up' : 'invite_unknown' };
    }
    const invite = await store.findInvite(inviteCodeHash);
    if (invite === null) {
      await bestEffort(() => store.releaseInviteUse(inviteCodeHash!));
      return { ok: false, error: 'invite_unknown' };
    }
    allowance = inviteAllowance(invite);
    // With an invite, an attestation is optional: a verified App Attest key is kept for later checks, a failed one
    // costs nothing.
    if (request.attestation.kind === 'appAttest' && request.platform === 'ios') {
      try {
        if ((await verifyAttestation(ports, request)) === 'ok') attestKeyId = request.attestation.keyId;
      } catch {
        // best effort
      }
    }
  } else {
    const verdict = await verifyAttestation(ports, request);
    if (verdict === 'invalid') return { ok: false, error: 'attestation_invalid' };
    if (verdict === 'unavailable') throw new Unavailable('attestation');
    if (request.attestation.kind === 'appAttest') attestKeyId = request.attestation.keyId;
    allowance = starterAllowance(limits);
  }

  const release = async () => {
    await bestEffort(() => store.releaseNewKey(day));
    if (inviteCodeHash !== null) await bestEffort(() => store.releaseInviteUse(inviteCodeHash!));
  };
  if (!(await store.reserveNewKey(day, limits.maxNewKeysPerDay))) {
    if (inviteCodeHash !== null) await bestEffort(() => store.releaseInviteUse(inviteCodeHash!));
    return { ok: false, error: 'daily_cap' };
  }

  const installSecret = secrets.random();
  let created: { key: string; hash: string };
  try {
    created = await provisioner.create({ name: keyName(installHash), limitUsd: allowance.limitUsd, reset: allowance.resets });
  } catch (error) {
    await release();
    throw error;
  }
  try {
    await store.saveNewInstall({
      install: {
        installHash,
        platform: request.platform,
        secretHash: await secrets.hash('secret', installSecret),
        attestKeyId,
        openRouterKeyHash: created.hash,
        allowanceKind: allowance.kind,
        createdDay: day,
        rotatedMonth: null,
        rotations: 0,
        version: 0,
        heldUsd: null,
        heldUntilDay: null,
        usageMark: 0,
        usageMarkDay: day,
      },
      inviteCodeHash,
    });
  } catch (error) {
    await bestEffort(() => provisioner.delete(created.hash));
    await release();
    throw new Unavailable('store', { cause: error });
  }
  return { ok: true, openRouterKey: created.key, installSecret, allowance };
}

/** Checks the request's attestation against its platform and a one-time challenge of this service. */
async function verifyAttestation(ports: RegisterPorts, request: RegisterRequest): Promise<'ok' | 'invalid' | 'unavailable'> {
  const { attestation, platform } = request;
  const nowSeconds = Math.floor(ports.clock.now().getTime() / 1000);
  if (attestation.kind === 'appAttest') {
    if (platform !== 'ios') return 'invalid';
    if (!(await ports.store.consumeChallenge(attestation.challenge, nowSeconds))) return 'invalid';
    const verdict = await ports.appAttest.verify(attestation);
    return verdict.ok ? 'ok' : verdict.reason;
  }
  if (attestation.kind === 'playIntegrity') {
    if (platform !== 'android') return 'invalid';
    const verdict = await ports.playIntegrity.verify(attestation.token);
    if (!verdict.ok) return verdict.reason;
    return (await ports.store.consumeChallenge(verdict.nonce, nowSeconds)) ? 'ok' : 'invalid';
  }
  return 'invalid';
}

async function bestEffort(action: () => Promise<unknown>): Promise<void> {
  try {
    await action();
  } catch {
    // Cleanup after a failure: the original error is what the caller sees.
  }
}
