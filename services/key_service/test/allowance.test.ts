// SPDX-License-Identifier: AGPL-3.0-or-later
// The subscription's limit math and the held allowance (pure rules).
import { describe, expect, it } from 'vitest';
import {
  acceptsEnvironment,
  endedLimitUsd,
  movedRemainingUsd,
  periodAllowanceUsd,
  periodStartLimitUsd,
  unusedSince,
} from '../src/domain/allowance.ts';
import { daysBefore, heldOnDelete, monthEndDay, registrationPath, restoredLimitUsd, rotatedLimitUsd } from '../src/domain/rules.ts';
import type { Allowance } from '../src/domain/rules.ts';

const config = { mode: 'production' as const, productId: 'p', allowanceUsd: 1.08, sandboxAllowanceUsd: 0.01 };
const monthly: Allowance = { kind: 'invite', limitUsd: 1, resets: 'monthly' };
const oneOff: Allowance = { kind: 'starter', limitUsd: 0.05, resets: 'never' };
const period: Allowance = { kind: 'subscription', limitUsd: 1.08, resets: 'period', periodEndDay: '2027-02-15' };

describe('the limit math', () => {
  it('sets usage + allowance at a period start and usage at the end', () => {
    expect(periodStartLimitUsd(0.3, 1.08)).toBe(1.38);
    expect(periodStartLimitUsd(-1, 1.08)).toBe(1.08);
    expect(endedLimitUsd(0.123456789)).toBe(0.123457);
    expect(movedRemainingUsd(1.08, 0.3)).toBe(0.78);
    expect(movedRemainingUsd(1, 2)).toBe(0);
  });

  it('grants the sandbox amount to sandbox purchases and takes only sandbox ones in sandbox mode', () => {
    expect(periodAllowanceUsd(config, false)).toBe(1.08);
    expect(periodAllowanceUsd(config, true)).toBe(0.01);
    expect(acceptsEnvironment('off', true)).toBe(false);
    expect(acceptsEnvironment('sandbox', true)).toBe(true);
    expect(acceptsEnvironment('sandbox', false)).toBe(false);
    expect(acceptsEnvironment('production', false)).toBe(true);
    expect(acceptsEnvironment('production', true)).toBe(true);
  });

  it('carries a period\'s rest over on a rotation, like a one-off amount', () => {
    expect(rotatedLimitUsd(period, 0.4)).toBe(0.4);
    expect(rotatedLimitUsd(period, null)).toBe(0);
  });
});

describe('the held allowance', () => {
  const now = new Date('2027-01-15T10:00:00Z');

  it('holds the rest until the period\'s or the month\'s end, a one-off amount until spent', () => {
    expect(heldOnDelete(period, 0.7, now)).toEqual({ heldUsd: 0.7, heldUntilDay: '2027-02-15' });
    expect(heldOnDelete(monthly, 0.25, now)).toEqual({ heldUsd: 0.25, heldUntilDay: '2027-01-31' });
    expect(heldOnDelete(oneOff, -0.01, now)).toEqual({ heldUsd: 0, heldUntilDay: null });
  });

  it('gives back what is held while it counts, then a full monthly or period allowance; a one-off one only what was held', () => {
    expect(restoredLimitUsd(monthly, { heldUsd: 0.25, heldUntilDay: '2027-01-31' }, '2027-01-20')).toBe(0.25);
    expect(restoredLimitUsd(monthly, { heldUsd: 0.25, heldUntilDay: '2027-01-31' }, '2027-02-01')).toBe(1);
    expect(restoredLimitUsd(period, { heldUsd: 0.7, heldUntilDay: '2027-02-15' }, '2027-02-16')).toBe(1.08);
    expect(restoredLimitUsd(oneOff, { heldUsd: 0.03, heldUntilDay: null }, '2030-01-01')).toBe(0.03);
    expect(restoredLimitUsd(oneOff, { heldUsd: null, heldUntilDay: null }, '2027-01-20')).toBe(0);
    expect(restoredLimitUsd(monthly, { heldUsd: null, heldUntilDay: null }, '2027-01-20')).toBe(1);
  });

  it('finds unused keys from the usage mark alone', () => {
    expect(unusedSince(0.2, 0.2, '2027-01-01', '2027-01-01')).toBe(true);
    expect(unusedSince(0.2, 0.21, '2027-01-01', '2027-01-10')).toBe(false);
    expect(unusedSince(0.2, 0.2, '2027-01-11', '2027-01-10')).toBe(false);
    expect(daysBefore('2027-03-16', 60)).toBe('2027-01-15');
    expect(monthEndDay(new Date('2028-02-10T00:00:00Z'))).toBe('2028-02-29');
  });
});

describe('the starter switch', () => {
  it('asks for an invite code when the starter is off, whatever the attestation', () => {
    expect(registrationPath(undefined, 'playIntegrity', false)).toEqual({ kind: 'invite_required' });
    expect(registrationPath('abc', 'none', false)).toEqual({ kind: 'invite', code: 'ABC' });
    expect(registrationPath(undefined, 'playIntegrity', true)).toEqual({ kind: 'attestation' });
  });
});
