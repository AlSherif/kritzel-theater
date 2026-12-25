// SPDX-License-Identifier: AGPL-3.0-or-later
// Redeem an invite code for an install that is already registered (POST /v1/installs/{installId}/invite), e.g. a
// public install with the starter whose family got a beta code later. The key's limit becomes the install's best
// invite allowance. Redeeming the same code twice from one install changes nothing and uses nothing.
import { Unavailable } from '../ports.ts';
import type { Clock, KeyProvisioner, Secrets, Store } from '../ports.ts';
import { bestInviteAllowance, dayOf, inviteState, normalizeInviteCode } from './rules.ts';
import type { Allowance } from './rules.ts';

export interface RedeemRequest {
  installId: string;
  presentedSecret: string | null;
  inviteCode: string;
}

export type RedeemError = 'unauthorized' | 'invite_unknown' | 'invite_expired' | 'invite_used_up';

export type RedeemResult = { ok: true; allowance: Allowance } | { ok: false; error: RedeemError };

export interface RedeemPorts {
  store: Store;
  provisioner: KeyProvisioner;
  secrets: Secrets;
  clock: Clock;
}

export async function redeemInvite(ports: RedeemPorts, request: RedeemRequest): Promise<RedeemResult> {
  const { store, provisioner, secrets, clock } = ports;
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

  if (await store.hasRedeemed(codeHash, install.installHash)) {
    return { ok: true, allowance: bestInviteAllowance(await store.invitesOf(install.installHash))! };
  }
  const day = dayOf(clock.now());
  if (!(await store.reserveInviteUse(codeHash, day))) {
    const state = inviteState(await store.findInvite(codeHash), day);
    return { ok: false, error: state === 'expired' ? 'invite_expired' : state === 'used_up' ? 'invite_used_up' : 'invite_unknown' };
  }

  const invite = await store.findInvite(codeHash);
  const allowance = bestInviteAllowance([...(await store.invitesOf(install.installHash)), ...(invite ? [invite] : [])]);
  if (invite === null || allowance === null) {
    await store.releaseInviteUse(codeHash).catch(() => {});
    return { ok: false, error: 'invite_unknown' };
  }
  try {
    await provisioner.setLimit(install.openRouterKeyHash, { limitUsd: allowance.limitUsd, reset: allowance.resets });
  } catch (error) {
    await store.releaseInviteUse(codeHash).catch(() => {});
    throw error;
  }
  try {
    await store.saveRedemption(install.installHash, codeHash);
  } catch (error) {
    await store.releaseInviteUse(codeHash).catch(() => {});
    throw new Unavailable('store', { cause: error });
  }
  return { ok: true, allowance };
}
