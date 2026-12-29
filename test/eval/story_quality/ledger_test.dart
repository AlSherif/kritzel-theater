// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart'
    show KeyInfo;

import 'ledger.dart';

// The batch's budget guard (plan quality-harness, T5; Decisions 1 and 2): a run doesn't start
// above its cap, above the batch's cap or into the reserve, stops at its cap, and leaves one
// row in the ledger. No key, no network: the key's status is a function.

void main() {
  final budget = BatchBudget.load();
  Future<KeyInfo> Function() key(List<double> usage, {double? remaining}) {
    var call = 0;
    return () async => KeyInfo(
        usageUsd: usage[call < usage.length ? call++ : usage.length - 1],
        remainingUsd: remaining);
  }

  /// The committed budget with the key's usage at approval recorded, as round 0 leaves it.
  BatchBudget marked([double usageAtApproval = 0]) => BatchBudget(
      batchCapUsd: budget.batchCapUsd,
      keyCreditUsd: budget.keyCreditUsd,
      keyUsageAtApprovalUsd: usageAtApproval,
      rounds: budget.rounds,
      reserves: budget.reserves);

  late Directory dir;
  late String ledger;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('ledger');
    ledger = '${dir.path}/story-quality.md';
    File(ledger).writeAsStringSync('# Story quality\n\n'
        '## Budget ledger\n\nEvery paid run.\n\n$ledgerTableHeader\n\n'
        '## Round 0\n\nNothing yet.\n');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('the committed budget: 23.90 USD in the paid rounds, 6.10 USD held back',
      () {
    expect(budget.batchCapUsd, 23.90);
    // Plan new-cards, Decision 9: 1.00 USD moved from the other batches' reserve.
    expect(budget.rounds['new-cards'], 1.00);
    // The DeepSeek comparison (the owner, 2026-12-28): 0.40 USD moved from what round 1 left.
    expect(budget.rounds['deepseek-check'], 0.40);
    // The second DeepSeek test (the owner, 2026-12-28): 0.70 USD moved from the reserve for
    // the dearer final run.
    expect(budget.rounds['deepseek-check-2'], 0.70);
    // The names check (the owner, 2026-12-28: "the bigger version is okay"): 0.60 USD moved
    // from the same reserve.
    expect(budget.rounds['names-check'], 0.60);
    // Plan eval-inputs (the owner, 2026-12-29: "Yes go ahead"): 1.60 USD moved from the same
    // reserve.
    expect(budget.rounds['eval-inputs'], 1.60);
    expect(budget.rounds['round-1-variants'], 7.25);
    expect(budget.rounds['quality-harness'], 0);
    expect(budget.rounds.values.fold<double>(0, (a, b) => a + b),
        closeTo(budget.batchCapUsd, 1e-9));
    expect(budget.reserveHeld(), closeTo(6.10, 1e-9));
    expect(budget.reserveHeld(released: {'dearer-final-run'}), 2.00);
    expect(budget.batchCapUsd + budget.reserveHeld(), budget.keyCreditUsd);
  });

  test(
      'the committed page has the ledger\'s table, and its rows fit the budget',
      () {
    final page = File(ledgerFile).readAsStringSync();
    expect(page, contains('$ledgerHeading\n'));
    expect(page, contains(ledgerTableHeader));
    // Every row is a plan of the batch, and the sum stays under the batch's cap.
    for (final row in ledgerRows()) {
      expect(budget.rounds.keys, contains(row.split('|')[2].trim()),
          reason: row);
    }
    expect(ledgerSpent(), lessThanOrEqualTo(budget.batchCapUsd));
  });

  test('this plan may not start a paid run: its cap is zero', () async {
    await expectLater(
        startPlanRun(
            plan: 'quality-harness',
            round: 'dry',
            keyStatus: key([0]),
            budget: marked(),
            file: ledger),
        throwsA(isA<RunRefused>()));
    await expectLater(
        startPlanRun(
            plan: 'no-such-plan',
            round: 'x',
            keyStatus: key([0]),
            budget: marked(),
            file: ledger),
        throwsA(isA<RunRefused>()));
  });

  test('a run estimated above its cap is refused before the key is asked',
      () async {
    var asked = 0;
    await expectLater(
        startPlanRun(
            plan: 'round-0-baseline',
            round: 'r0',
            estimateUsd: 3.20,
            keyStatus: () async {
              asked++;
              return const KeyInfo(usageUsd: 0);
            },
            budget: marked(),
            file: ledger),
        throwsA(isA<RunRefused>()
            .having((e) => e.reason, 'reason', contains('above its cap'))));
    expect(asked, 0);
  });

  test('a run that would take the batch above its cap is refused', () async {
    appendLedgerRow(
        const LedgerRow(
            date: '2026-12-27',
            plan: 'round-1-variants',
            round: 'r1',
            capUsd: 7.65,
            spentUsd: 21.20,
            balanceLeftUsd: 8.80),
        file: ledger);
    expect(ledgerSpent(file: ledger), 21.20);
    await expectLater(
        startPlanRun(
            plan: 'round-0-baseline',
            round: 'r0',
            keyStatus: key([21.20]),
            budget: marked(),
            file: ledger),
        throwsA(isA<RunRefused>()
            .having((e) => e.reason, 'reason', contains('batch\'s cap'))));
  });

  test('a run that would reach into the reserve is refused', () async {
    // The key holds 9.20 USD: 3.15 more would leave 6.05, under the 6.10 USD held back.
    await expectLater(
        startPlanRun(
            plan: 'round-0-baseline',
            round: 'r0',
            keyStatus: key([20.80]),
            budget: marked(),
            file: ledger),
        throwsA(isA<RunRefused>()
            .having((e) => e.reason, 'reason', contains('reserve'))));
    // With the reserve for the dearer final run released by the owner, it fits.
    final run = await startPlanRun(
        plan: 'round-0-baseline',
        round: 'r0',
        keyStatus: key([19.00]),
        released: {'dearer-final-run'},
        budget: marked(),
        file: ledger);
    expect(run.capUsd, 3.15);
    // The key's own remaining limit counts before the credit on file.
    await expectLater(
        startPlanRun(
            plan: 'round-0-baseline',
            round: 'r0',
            keyStatus: key([0], remaining: 5.00),
            budget: marked(),
            file: ledger),
        throwsA(isA<RunRefused>()));
  });

  test('a plan that runs in parts has only what it has left', () async {
    appendLedgerRow(
        const LedgerRow(
            date: '2026-12-27',
            plan: 'round-1-variants',
            round: 'r1 part 1',
            capUsd: 7.25,
            spentUsd: 7.00,
            balanceLeftUsd: 23.00),
        file: ledger);
    expect(ledgerSpent(file: ledger, plan: 'round-1-variants'), 7.00);
    expect(ledgerSpent(file: ledger, plan: 'final-round'), 0);
    // The key's usage counts its earlier batches (4 USD before the credit): 11 used, 7 of it
    // since.
    final run = await startPlanRun(
        plan: 'round-1-variants',
        round: 'r1 part 2',
        keyStatus: key([11.00]),
        budget: marked(4.00),
        file: ledger);
    expect(run.capUsd, closeTo(0.25, 1e-9));
    expect(() => run.hold(0.30), throwsA(isA<CapReached>()));
    appendLedgerRow(
        const LedgerRow(
            date: '2026-12-27',
            plan: 'round-1-variants',
            round: 'r1 part 2',
            capUsd: 0.25,
            spentUsd: 0.25,
            balanceLeftUsd: 22.75),
        file: ledger);
    await expectLater(
        startPlanRun(
            plan: 'round-1-variants',
            round: 'r1 part 3',
            keyStatus: key([11.25]),
            budget: marked(4.00),
            file: ledger),
        throwsA(isA<RunRefused>()
            .having((e) => e.reason, 'reason', contains('nothing is left'))));
  });

  test('a run whose key can\'t be read at the end still leaves its row',
      () async {
    var calls = 0;
    final run = await RunBudget.start(
        plan: 'round-0-baseline',
        round: 'r0',
        capUsd: 3.15,
        keyStatus: () async {
          if (calls++ > 0) throw const SocketException('offline');
          return const KeyInfo(usageUsd: 1.00, remainingUsd: 29.00);
        },
        now: () => DateTime.utc(2026, 12, 27));
    run.hold(2.00);
    run.settle(2.00, 1.75);
    final row = await run.finish();
    expect(row.spentUsd, 1.75);
    expect(row.balanceLeftUsd, isNull);
    expect(row.note, contains('could not be read'));
  });

  test('the credit on file is a balance only from the usage recorded with it',
      () async {
    const info = KeyInfo(usageUsd: 9.00);
    expect(balanceOf(info, keyCreditUsd: 30), isNull);
    expect(balanceOf(info, keyCreditUsd: 30, keyUsageAtCreditUsd: 4.00), 25.00);
    expect(
        balanceOf(const KeyInfo(usageUsd: 9.00, remainingUsd: 12.00),
            keyCreditUsd: 30, keyUsageAtCreditUsd: 4.00),
        12.00);
    // Round 0 recorded it before its first send (2026-12-26: the key had used nothing).
    expect(budget.keyUsageAtApprovalUsd, 0);
    // Without it, a key without a remaining limit starts no run.
    await expectLater(
        startPlanRun(
            plan: 'round-0-baseline',
            round: 'r0',
            keyStatus: key([0]),
            budget: BatchBudget(
                batchCapUsd: budget.batchCapUsd,
                keyCreditUsd: budget.keyCreditUsd,
                rounds: budget.rounds,
                reserves: budget.reserves),
            file: ledger),
        throwsA(isA<RunRefused>()
            .having((e) => e.reason, 'reason', contains('balance'))));
  });

  test('a key that can\'t say its balance starts no run', () async {
    await expectLater(
        RunBudget.start(plan: 'p', round: 'r', capUsd: 1, keyStatus: key([0])),
        throwsA(isA<RunRefused>()
            .having((e) => e.reason, 'reason', contains('balance'))));
  });

  test('a run stops at its cap and appends its row', () async {
    final run = await startPlanRun(
        plan: 'round-0-baseline',
        round: 'r0',
        keyStatus: key([1.00, 3.10]),
        now: () => DateTime.utc(2026, 12, 27, 9),
        budget: marked(),
        file: ledger);
    run.hold(1.50);
    run.settle(1.50, 1.20);
    run.hold(1.90);
    // 1.20 spent and 1.90 held: 0.10 more doesn't fit under 3.15.
    expect(() => run.hold(0.10), throwsA(isA<CapReached>()));
    run.settle(1.90, 1.88);
    expect(run.spentUsd, closeTo(3.08, 1e-9));
    expect(() => run.hold(0.10), throwsA(isA<CapReached>()));

    final row = await run.finish(note: '180 stories');
    // The key's own count is the ledger's number.
    expect(row.spentUsd, closeTo(2.10, 1e-9));
    expect(row.balanceLeftUsd, closeTo(26.90, 1e-9));
    expect(row.note, contains('the sends\' own sum: 3.0800'));
    appendLedgerRow(row, file: ledger);

    final text = File(ledger).readAsStringSync();
    expect(
        text,
        contains('$ledgerTableHeader\n'
            '| 2026-12-27 | round-0-baseline | r0 | 3.1500 | 2.1000 | 26.9000 | '
            '180 stories; the sends\' own sum: 3.0800 |\n'));
    // The row stands in the ledger's table, before the next section.
    expect(text.indexOf('| 2026-12-27'), lessThan(text.indexOf('## Round 0')));
    expect(ledgerRows(file: ledger), hasLength(1));
    expect(ledgerSpent(file: ledger), closeTo(2.10, 1e-9));

    appendLedgerRow(
        const LedgerRow(
            date: '2026-12-28',
            plan: 'round-1-variants',
            round: 'r1',
            capUsd: 7.65,
            spentUsd: 7.00,
            balanceLeftUsd: null,
            note: 'a | b'),
        file: ledger);
    expect(ledgerRows(file: ledger), hasLength(2));
    expect(ledgerRows(file: ledger).last, contains('| unknown | a / b |'));
    expect(ledgerSpent(file: ledger), closeTo(9.10, 1e-9));
  });

  test('a ledger that can\'t be written is an error', () {
    final empty = '${dir.path}/empty.md';
    File(empty).writeAsStringSync('# Nothing\n');
    const row = LedgerRow(
        date: '2026-12-27',
        plan: 'p',
        round: 'r',
        capUsd: 1,
        spentUsd: 0,
        balanceLeftUsd: 1);
    expect(() => appendLedgerRow(row, file: empty), throwsStateError);
    File(empty)
        .writeAsStringSync('# Nothing\n\n## Budget ledger\n\nNo table.\n');
    expect(() => appendLedgerRow(row, file: empty), throwsStateError);
    expect(ledgerRows(file: empty), isEmpty);
  });

  test('a dry run asks no key and holds its sends against a small cap',
      () async {
    final run = RunBudget.dryRun();
    run.hold(0.5);
    run.settle(0.5, 0);
    final row = await run.finish();
    expect(row.spentUsd, 0);
    expect(row.balanceLeftUsd, isNull);
  });
}
