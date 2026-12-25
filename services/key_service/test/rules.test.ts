// SPDX-License-Identifier: AGPL-3.0-or-later
import { describe, expect, it } from 'vitest';
import {
  afterRotation,
  better,
  bestInviteAllowance,
  canRotate,
  dayOf,
  inviteState,
  keyName,
  monthOf,
  normalizeInviteCode,
  redeemedLimitUsd,
  registrationPath,
  rotatedLimitUsd,
  starterAllowance,
} from '../src/domain/rules.ts';
import type { Invite, Limits } from '../src/domain/rules.ts';

const limits: Limits = { starterEnabled: true, starterUsd: 0.05, maxNewKeysPerDay: 200, maxRotationsPerMonth: 1 };
const invite = (over: Partial<Invite> = {}): Invite => ({
  codeHash: 'c',
  allowanceUsd: 1,
  monthly: true,
  maxUses: 3,
  uses: 0,
  expiresDay: '2027-03-31',
  ...over,
});

describe('days', () => {
  it('uses UTC days and months', () => {
    const at = new Date('2026-12-31T23:30:00-02:00');
    expect(dayOf(at)).toBe('2027-01-01');
    expect(monthOf(at)).toBe('2027-01');
  });
});

describe('invite codes', () => {
  it('ignores case, spaces and dashes', () => {
    expect(normalizeInviteCode(' abcd-efgh 23 ')).toBe('ABCDEFGH23');
  });

  it('is ok until used up or past its last day', () => {
    expect(inviteState(invite(), '2027-03-31')).toBe('ok');
    expect(inviteState(invite(), '2027-04-01')).toBe('expired');
    expect(inviteState(invite({ uses: 3 }), '2027-01-01')).toBe('used_up');
    expect(inviteState(invite({ uses: 2 }), '2027-01-01')).toBe('ok');
    expect(inviteState(null, '2027-01-01')).toBe('unknown');
  });

  it('picks the best allowance: monthly before any one-off, then the larger amount', () => {
    expect(bestInviteAllowance([])).toBeNull();
    expect(bestInviteAllowance([invite({ allowanceUsd: 1 }), invite({ allowanceUsd: 2, monthly: false })])).toEqual({
      kind: 'invite',
      limitUsd: 1,
      resets: 'monthly',
    });
    expect(bestInviteAllowance([invite({ allowanceUsd: 1, monthly: false }), invite({ allowanceUsd: 3, monthly: false })])).toEqual({
      kind: 'invite',
      limitUsd: 3,
      resets: 'never',
    });
    expect(bestInviteAllowance([invite({ allowanceUsd: 1 }), invite({ allowanceUsd: 2 })])!.limitUsd).toBe(2);
  });

  it('raises a key by a redeemed code without refilling a one-off', () => {
    const starter = starterAllowance(limits);
    const oneOff = (usd: number) => ({ kind: 'invite' as const, limitUsd: usd, resets: 'never' as const });
    const monthly = (usd: number) => ({ kind: 'invite' as const, limitUsd: usd, resets: 'monthly' as const });
    expect(better(oneOff(1), starter)).toBe(true);
    expect(better(oneOff(0.01), starter)).toBe(false);
    expect(better(monthly(0.5), oneOff(5))).toBe(true);
    expect(better(oneOff(5), monthly(0.5))).toBe(false);
    // A rotated one-off key with 0.05 limit gets only the increase from 1 to 2 USD.
    expect(redeemedLimitUsd(oneOff(1), oneOff(2), 0.05)).toBeCloseTo(1.05);
    expect(redeemedLimitUsd(starter, oneOff(1), 0.05)).toBeCloseTo(1);
    expect(redeemedLimitUsd(starter, monthly(1), 0.02)).toBe(1);
  });
});

describe('registration path', () => {
  it('prefers an invite, then an attestation, else denies', () => {
    expect(registrationPath('ab-cd', 'appAttest')).toEqual({ kind: 'invite', code: 'ABCD' });
    expect(registrationPath(undefined, 'playIntegrity')).toEqual({ kind: 'attestation' });
    expect(registrationPath(' - ', 'none')).toEqual({ kind: 'denied' });
    expect(registrationPath(undefined, 'none')).toEqual({ kind: 'denied' });
  });

  it('gives the starter as a one-off', () => {
    expect(starterAllowance(limits)).toEqual({ kind: 'starter', limitUsd: 0.05, resets: 'never' });
  });
});

describe('rotation', () => {
  it('is capped per calendar month', () => {
    expect(canRotate({ rotatedMonth: null, rotations: 0 }, '2027-01', limits)).toBe(true);
    expect(canRotate({ rotatedMonth: '2027-01', rotations: 1 }, '2027-01', limits)).toBe(false);
    expect(canRotate({ rotatedMonth: '2026-12', rotations: 1 }, '2027-01', limits)).toBe(true);
    expect(afterRotation({ rotatedMonth: '2026-12', rotations: 1 }, '2027-01')).toEqual({ rotatedMonth: '2027-01', rotations: 1 });
    expect(afterRotation({ rotatedMonth: '2027-01', rotations: 1 }, '2027-01')).toEqual({ rotatedMonth: '2027-01', rotations: 2 });
  });

  it('never refills a one-off allowance', () => {
    const starter = starterAllowance(limits);
    expect(rotatedLimitUsd(starter, 0.02)).toBe(0.02);
    expect(rotatedLimitUsd(starter, null)).toBe(0);
    expect(rotatedLimitUsd(starter, -1)).toBe(0);
    expect(rotatedLimitUsd(starter, 9)).toBe(0.05);
    expect(rotatedLimitUsd({ kind: 'invite', limitUsd: 1, resets: 'monthly' }, 0.1)).toBe(1);
  });

  it('names keys by the first 8 characters of the install hash', () => {
    expect(keyName('0123456789abcdef')).toBe('kritzel-01234567');
  });
});
