// SPDX-License-Identifier: AGPL-3.0-or-later
// Redeem an invite code for an install that is already registered (POST /v1/installs/{installId}/invite), e.g. a
// public install with the starter whose family got a beta code later. Only a code that makes the allowance better
// is used: a monthly one sets the key's monthly limit, a one-off one adds its increase to the key's limit. The
// redemption is recorded only if no rotation or other redemption of the install came in between; otherwise the
// limit goes back and the app asks again. Redeeming the same code twice from one install changes nothing.
import { Unavailable } from '../ports.ts';
import type { Clock, KeyProvisioner, Secrets, Store } from '../ports.ts';
import { currentAllowance } from './install_allowance.ts';
import {
  better,
  bestInviteAllowance,
  dayOf,
  inviteAllowance,
  inviteState,
  normalizeInviteCode,
  redeemedLimitUsd,
} from './rules.ts';
import type { Allowance, InviteState, Limits, Reset } from './rules.ts';

export interface RedeemRequest {
  installId: string;
  presentedSecret: string | null;
  inviteCode: string;
}

export type RedeemError = 'unauthorized' | 'invite_unknown' | 'invite_expired' | 'invite_used_up' | 'install_busy' | 'no_key';

export type RedeemResult = { ok: true; allowance: Allowance } | { ok: false; error: RedeemError };

export interface RedeemPorts {
  store: Store;
  provisioner: KeyProvisioner;
  secrets: Secrets;
  clock: Clock;
  limits: Limits;
}

function inviteError(state: InviteState): RedeemError {
  return state === 'expired' ? 'invite_expired' : state === 'used_up' ? 'invite_used_up' : 'invite_unknown';
}

export async function redeemInvite(ports: RedeemPorts, request: RedeemRequest): Promise<RedeemResult> {
  const { store, provisioner, secrets, clock, limits } = ports;
  const install = await store.findInstall(await secrets.hash('install', request.installId));
  if (
    install === null ||
    request.presentedSecret === null ||
    !secrets.same(await secrets.hash('secret', request.presentedSecret), install.secretHash)
  ) {
    return { ok: false, error: 'unauthorized' };
  }
  const code = normalizeInviteCode(request.inviteCode);
  if (code === '') return { ok: false, error: 'invite_unknown' };
  const codeHash = await secrets.hash('invite', code);

  const day = dayOf(clock.now());
  const before = await currentAllowance(store, install, limits, day);
  if (await store.hasRedeemed(codeHash, install.installHash)) return { ok: true, allowance: before };
  // A running subscription stands; a code stays unused for another device of the family.
  if (before.kind === 'subscription') return { ok: true, allowance: before };
  // A key-less install (disconnected) sets up again first; the code is redeemed then.
  const key = install.openRouterKeyHash;
  if (key === null) return { ok: false, error: 'no_key' };

  const invite = await store.findInvite(codeHash);
  const state = inviteState(invite, day);
  if (invite === null || state !== 'ok') return { ok: false, error: inviteError(state) };
  // A code that doesn't make the allowance better stays unused, for another device of the family.
  const after = inviteAllowance(invite);
  if (!better(after, before)) return { ok: true, allowance: before };
  if (!(await store.reserveInviteUse(codeHash, day))) {
    return { ok: false, error: inviteError(inviteState(await store.findInvite(codeHash), day)) };
  }
  const release = () => store.releaseInviteUse(codeHash).catch(() => {});

  let previous: { limitUsd: number; reset: Reset };
  try {
    const current = await provisioner.limitOf(key);
    if (current === null) {
      // The key is gone (a rotation just replaced it): the app asks again.
      await release();
      return { ok: false, error: 'install_busy' };
    }
    previous = { limitUsd: current.limitUsd, reset: current.reset };
    await provisioner.setLimit(key, {
      limitUsd: redeemedLimitUsd(before, after, current.limitUsd),
      reset: after.resets,
    });
  } catch (error) {
    await release();
    throw error;
  }

  let saved: boolean;
  try {
    saved = await store.saveRedemption(install.installHash, install.version, codeHash);
  } catch (error) {
    await restore(provisioner, key, previous);
    await release();
    throw new Unavailable('store', { cause: error });
  }
  if (saved) return { ok: true, allowance: after };

  await release();
  // The same code redeemed at the same moment from this install: that request set the same limit and won.
  if (await store.hasRedeemed(codeHash, install.installHash)) {
    return { ok: true, allowance: bestInviteAllowance(await store.invitesOf(install.installHash)) ?? after };
  }
  // A rotation or another redemption came first: put the limit back (the key may be gone already).
  await restore(provisioner, key, previous);
  return { ok: false, error: 'install_busy' };
}

async function restore(provisioner: KeyProvisioner, hash: string, previous: { limitUsd: number; reset: Reset }): Promise<void> {
  try {
    await provisioner.setLimit(hash, previous);
  } catch {
    // Best effort: a key a rotation already deleted needs nothing.
  }
}
