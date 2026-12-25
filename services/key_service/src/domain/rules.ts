// SPDX-License-Identifier: AGPL-3.0-or-later
// The key service's rules (ADR-0027): allowances, invite codes, the daily cap and key rotation. Pure: no Workers,
// D1, HTTP or crypto; the use cases feed them values and the ports carry them out.

export type Platform = 'ios' | 'android';
export type AllowanceKind = 'invite' | 'starter' | 'subscription';
/**
 * monthly: OpenRouter resets the key's usage on the 1st (UTC); never: a one-off amount; period: the store
 * subscription's allowance, renewed by the service at each verified period start (the key itself has no reset).
 */
export type Reset = 'monthly' | 'never' | 'period';

/** What an install may spend through its OpenRouter key. */
export interface Allowance {
  kind: AllowanceKind;
  limitUsd: number;
  resets: Reset;
  /** The last day of the subscription's current period, YYYY-MM-DD (UTC); only for `period`. */
  periodEndDay?: string;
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
  /** OpenRouter's id of the install's current key; null after a disconnect or the clean-up deleted it. */
  openRouterKeyHash: string | null;
  allowanceKind: AllowanceKind;
  createdDay: string;
  rotatedMonth: string | null;
  rotations: number;
  /** Bumped by every rotation, redemption, purchase event and key deletion, so two that run at once can't both win. */
  version: number;
  /** What was left of the allowance when the key was deleted (USD); null when nothing is held. */
  heldUsd: number | null;
  /** The last day `heldUsd` counts (the period's or month's end); null: until it is spent (a one-off allowance). */
  heldUntilDay: string | null;
  /** The key's total usage when it was last seen changing (USD), for the clean-up of unused keys. */
  usageMark: number;
  /** The day of `usageMark`, YYYY-MM-DD (UTC). */
  usageMarkDay: string;
}

export interface Limits {
  /** Whether a public install without an invite code gets the starter (off for the invite-only beta). */
  starterEnabled: boolean;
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

/** The last day of `at`'s month, YYYY-MM-DD (UTC). */
export function monthEndDay(at: Date): string {
  return dayOf(new Date(Date.UTC(at.getUTCFullYear(), at.getUTCMonth() + 1, 0)));
}

/** The day `days` days before `day` (YYYY-MM-DD, UTC). */
export function daysBefore(day: string, days: number): string {
  return dayOf(new Date(Date.parse(`${day}T00:00:00Z`) - days * 86_400_000));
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
  | { kind: 'denied' }
  | { kind: 'invite_required' };

/**
 * How a new install registers: an invite code wins (the larger allowance); without one, only a verified attestation
 * earns the starter, and only while the starter is on (`starterEnabled`; off in the invite-only beta); with neither the
 * request is denied.
 */
export function registrationPath(inviteCode: string | undefined, attestationKind: string, starterEnabled = true): Path {
  const code = inviteCode === undefined ? '' : normalizeInviteCode(inviteCode);
  if (code !== '') return { kind: 'invite', code };
  if (!starterEnabled) return { kind: 'invite_required' };
  if (attestationKind !== 'none') return { kind: 'attestation' };
  return { kind: 'denied' };
}

/** Whether an install may rotate its key in `month` (a rotation creates a key, so it is capped). */
export function canRotate(install: Pick<Install, 'rotatedMonth' | 'rotations'>, month: string, limits: Limits): boolean {
  const used = install.rotatedMonth === month ? install.rotations : 0;
  return used < limits.maxRotationsPerMonth;
}

/**
 * How many reconnects (a key again after a Disconnect or the clean-up) an install may make in a month beyond its
 * rotations: a reconnect refills nothing, but each one makes a key and takes a slot of the daily cap, so a loop of
 * Disconnect and reconnect can't use up the cap for everyone.
 */
export const RECONNECTS_PER_MONTH = 3;

/** Whether an install without a key may get one again in `month` (it shares the rotation counter). */
export function canReconnect(install: Pick<Install, 'rotatedMonth' | 'rotations'>, month: string, limits: Limits): boolean {
  const used = install.rotatedMonth === month ? install.rotations : 0;
  return used < limits.maxRotationsPerMonth + RECONNECTS_PER_MONTH;
}

/**
 * The day after which a reconnected key with a monthly allowance gets its full limit back: a reconnect hands out only
 * what was held until the month's end, and OpenRouter's monthly reset clears the usage but keeps that smaller limit,
 * so the daily job raises it then (`refillHeldKeys`). Null when nothing was held or the allowance doesn't reset monthly.
 */
export function refillDayOf(allowance: Allowance, held: Pick<Install, 'heldUsd' | 'heldUntilDay'>, today: string): string | null {
  if (allowance.resets !== 'monthly' || held.heldUsd === null || held.heldUntilDay === null) return null;
  return today <= held.heldUntilDay ? held.heldUntilDay : null;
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

/**
 * The limit of the key a key-less install gets back (a reconnect after a disconnect or the clean-up): what was held
 * when its key was deleted, while the held period lasts; after that a monthly invite or a running subscription starts
 * full again, a one-off allowance keeps what was held (nothing when nothing was).
 */
export function restoredLimitUsd(
  allowance: Allowance,
  held: Pick<Install, 'heldUsd' | 'heldUntilDay'>,
  today: string,
): number {
  const holding = held.heldUsd !== null && (held.heldUntilDay === null || today <= held.heldUntilDay);
  if (holding) return Math.max(0, Math.min(allowance.limitUsd, held.heldUsd!));
  if (allowance.resets === 'never') return Math.max(0, Math.min(allowance.limitUsd, held.heldUsd ?? 0));
  return allowance.limitUsd;
}

/**
 * What an install keeps when its key is deleted: the key's remaining allowance, until the end of the current period
 * (a subscription's period end, the month's end for a monthly invite) or, for a one-off allowance, until it is spent.
 */
export function heldOnDelete(allowance: Allowance, remainingUsd: number, now: Date): { heldUsd: number; heldUntilDay: string | null } {
  const heldUsd = Math.round(Math.max(0, remainingUsd) * 1e6) / 1e6;
  if (allowance.resets === 'period') return { heldUsd, heldUntilDay: allowance.periodEndDay ?? dayOf(now) };
  if (allowance.resets === 'monthly') return { heldUsd, heldUntilDay: monthEndDay(now) };
  return { heldUsd, heldUntilDay: null };
}
