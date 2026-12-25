// SPDX-License-Identifier: AGPL-3.0-or-later
// The key service's rules (ADR-0027): allowances, invite codes, the daily cap and key rotation. Pure: no Workers,
// D1, HTTP or crypto; the use cases feed them values and the ports carry them out.

export type Platform = 'ios' | 'android';
export type AllowanceKind = 'invite' | 'starter';
export type Reset = 'monthly' | 'never';

/** What an install may spend through its OpenRouter key. */
export interface Allowance {
  kind: AllowanceKind;
  limitUsd: number;
  resets: Reset;
}

export interface Invite {
  codeHash: string;
  allowanceUsd: number;
  monthly: boolean;
  maxUses: number;
  uses: number;
  /** Last day the code can be redeemed, YYYY-MM-DD (UTC). */
  expiresDay: string;
}

export interface Install {
  installHash: string;
  platform: Platform;
  secretHash: string;
  attestKeyId: string | null;
  openRouterKeyHash: string;
  allowanceKind: AllowanceKind;
  createdDay: string;
  rotatedMonth: string | null;
  rotations: number;
  /** Bumped by every rotation and redemption, so two that run at once can't both win. */
  version: number;
}

export interface Limits {
  /** The one-time allowance of an attested public install (USD). */
  starterUsd: number;
  maxNewKeysPerDay: number;
  maxRotationsPerMonth: number;
}

/** YYYY-MM-DD in UTC. */
export function dayOf(at: Date): string {
  return at.toISOString().slice(0, 10);
}

/** YYYY-MM in UTC. */
export function monthOf(at: Date): string {
  return at.toISOString().slice(0, 7);
}

/** A code typed by a parent: case, spaces and dashes don't matter. */
export function normalizeInviteCode(code: string): string {
  return code.toUpperCase().replace(/[\s-]+/g, '');
}

export type InviteState = 'ok' | 'unknown' | 'expired' | 'used_up';

/** Whether a code can still be redeemed by a new install on `today`. */
export function inviteState(invite: Invite | null, today: string): InviteState {
  if (invite === null) return 'unknown';
  if (invite.expiresDay < today) return 'expired';
  if (invite.uses >= invite.maxUses) return 'used_up';
  return 'ok';
}

export function inviteAllowance(invite: Pick<Invite, 'allowanceUsd' | 'monthly'>): Allowance {
  return { kind: 'invite', limitUsd: invite.allowanceUsd, resets: invite.monthly ? 'monthly' : 'never' };
}

export function starterAllowance(limits: Limits): Allowance {
  return { kind: 'starter', limitUsd: limits.starterUsd, resets: 'never' };
}

/** Whether `a` is a better allowance than `b`: monthly beats any one-off (it comes back), then the larger amount. */
export function better(a: Allowance, b: Allowance): boolean {
  if (a.resets !== b.resets) return a.resets === 'monthly';
  return a.limitUsd > b.limitUsd;
}

/** The allowance of an install that redeemed these codes: the best one. Null when it redeemed none (a starter). */
export function bestInviteAllowance(invites: Pick<Invite, 'allowanceUsd' | 'monthly'>[]): Allowance | null {
  let best: Allowance | null = null;
  for (const invite of invites) {
    const candidate = inviteAllowance(invite);
    if (best === null || better(candidate, best)) best = candidate;
  }
  return best;
}

/**
 * The key's new limit when a redeemed code changes the install's allowance from `before` to `after` (a better one).
 * A monthly allowance sets its full monthly limit. A one-off one adds only the increase to what the key already has
 * (`currentLimitUsd`, which counts everything spent on this key), so a rotated key that carried over a remainder is
 * never refilled.
 */
export function redeemedLimitUsd(before: Allowance, after: Allowance, currentLimitUsd: number): number {
  if (after.resets === 'monthly') return after.limitUsd;
  return currentLimitUsd + Math.max(0, after.limitUsd - before.limitUsd);
}

/** The OpenRouter key's name: no install id, only the first 8 characters of its hash. */
export function keyName(installHash: string): string {
  return `kritzel-${installHash.slice(0, 8)}`;
}

export type Path =
  | { kind: 'invite'; code: string }
  | { kind: 'attestation' }
  | { kind: 'denied' };

/**
 * How a new install registers: an invite code wins (the larger allowance); without one, only a verified attestation
 * earns the starter; with neither the request is denied.
 */
export function registrationPath(inviteCode: string | undefined, attestationKind: string): Path {
  const code = inviteCode === undefined ? '' : normalizeInviteCode(inviteCode);
  if (code !== '') return { kind: 'invite', code };
  if (attestationKind !== 'none') return { kind: 'attestation' };
  return { kind: 'denied' };
}

/** Whether an install may rotate its key in `month` (a rotation creates a key, so it is capped). */
export function canRotate(install: Pick<Install, 'rotatedMonth' | 'rotations'>, month: string, limits: Limits): boolean {
  const used = install.rotatedMonth === month ? install.rotations : 0;
  return used < limits.maxRotationsPerMonth;
}

/** The install's rotation counter after one more rotation in `month`. */
export function afterRotation(install: Pick<Install, 'rotatedMonth' | 'rotations'>, month: string): {
  rotatedMonth: string;
  rotations: number;
} {
  return { rotatedMonth: month, rotations: (install.rotatedMonth === month ? install.rotations : 0) + 1 };
}

/**
 * The limit of the key that replaces an install's old one. A one-off allowance carries over only what is left
 * (`oldRemainingUsd`; null when the old key is gone counts as nothing left), so a rotation never refills it. A monthly
 * allowance gets its full limit back: OpenRouter counts usage per key, so a rotation can give at most one more month's
 * allowance, which is why rotations are capped per month.
 */
export function rotatedLimitUsd(allowance: Allowance, oldRemainingUsd: number | null): number {
  if (allowance.resets === 'monthly') return allowance.limitUsd;
  return Math.max(0, Math.min(allowance.limitUsd, oldRemainingUsd ?? 0));
}
