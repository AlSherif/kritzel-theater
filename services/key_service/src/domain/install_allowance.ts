// SPDX-License-Identifier: AGPL-3.0-or-later
// What an install may spend now: a running store subscription replaces an invite or the starter while it runs
// (plan subscription); otherwise the best invite code it redeemed, or the starter.
import type { Store } from '../ports.ts';
import { subscriptionAllowance } from './allowance.ts';
import { bestInviteAllowance, starterAllowance } from './rules.ts';
import type { Allowance, Install, Limits } from './rules.ts';

export async function currentAllowance(store: Store, install: Install, limits: Limits, today: string): Promise<Allowance> {
  const subscription = await store.activeSubscriptionOf(install.installHash, today);
  if (subscription !== null) return subscriptionAllowance(subscription.allowanceUsd, subscription.periodEndDay);
  return bestInviteAllowance(await store.invitesOf(install.installHash)) ?? starterAllowance(limits);
}
