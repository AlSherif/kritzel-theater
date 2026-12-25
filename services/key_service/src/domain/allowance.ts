// SPDX-License-Identifier: AGPL-3.0-or-later
// The subscription's limit math (plan subscription, ADR-0027 decision 5: re-derivable from OpenRouter's usage and the
// ledger). Subscription keys have no `limit_reset`: at each verified period start the key's limit becomes its usage
// plus the period's allowance, so whatever was left of the last period lapses; a refund, a revoke or an expiry sets the
// limit to the usage, so nothing more can be spent. Pure: the use cases read the usage and carry the limit out.
import type { Allowance } from './rules.ts';

export type PurchasesMode = 'off' | 'sandbox' | 'production';

export interface PurchaseConfig {
  /** off: the purchase and notification routes answer 404; sandbox: only sandbox purchases count; production: both. */
  mode: PurchasesMode;
  /** The store product id of the monthly subscription. */
  productId: string;
  /** The allowance of a paid period (USD; default 1.08 ≈ 1 EUR). */
  allowanceUsd: number;
  /** The allowance of a sandbox period (TestFlight, Play test tracks, Xcode), so testers can't spend the balance. */
  sandboxAllowanceUsd: number;
}

/** What a verified purchase or renewal is, for the ledger. */
export type PeriodKind = 'purchase' | 'renewal';
/** What ends a subscription's allowance, for the ledger. */
export type EndKind = 'refund' | 'revoke' | 'expire';

/** The allowance a verified period grants: the sandbox's token amount for a sandbox purchase. */
export function periodAllowanceUsd(config: PurchaseConfig, sandbox: boolean): number {
  return sandbox ? config.sandboxAllowanceUsd : config.allowanceUsd;
}

/** Whether the service takes a purchase from this environment in its mode (sandbox mode takes no real money). */
export function acceptsEnvironment(mode: PurchasesMode, sandbox: boolean): boolean {
  if (mode === 'off') return false;
  return mode === 'production' || sandbox;
}

/** The key's limit at a period start: its usage so far plus the period's allowance (the rest of the last one lapses). */
export function periodStartLimitUsd(usageUsd: number, allowanceUsd: number): number {
  return round(Math.max(0, usageUsd) + allowanceUsd);
}

/** The key's limit when the subscription ends (refund, revoke, expiry): its usage, so nothing more can be spent. */
export function endedLimitUsd(usageUsd: number): number {
  return round(Math.max(0, usageUsd));
}

/** A subscription's allowance as the API shows it. */
export function subscriptionAllowance(allowanceUsd: number, periodEndDay: string): Allowance {
  return { kind: 'subscription', limitUsd: allowanceUsd, resets: 'period', periodEndDay };
}

/**
 * What a restore on another install moves: the old key's remaining allowance (its limit minus its usage), which the
 * new key gets on top of its own usage; the old key is then limited to its usage.
 */
export function movedRemainingUsd(oldLimitUsd: number, oldUsageUsd: number): number {
  return round(Math.max(0, oldLimitUsd - oldUsageUsd));
}

/** Whether a key's usage stayed at the mark set on `markDay` until `cutoffDay` (the clean-up deletes such keys). */
export function unusedSince(markUsd: number, usageUsd: number, markDay: string, cutoffDay: string): boolean {
  return markDay <= cutoffDay && Math.abs(usageUsd - markUsd) < 1e-9;
}

/** Cents of a cent are noise; OpenRouter's limits are USD with up to 6 decimals. */
function round(usd: number): number {
  return Math.round(usd * 1e6) / 1e6;
}
