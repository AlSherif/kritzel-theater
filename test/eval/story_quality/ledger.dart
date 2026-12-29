// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart'
    show KeyInfo;

// The budget guard and ledger of the batch "Story quality" (plan quality-harness, T5; Decisions
// 1 and 2). One key serves every batch, so the cap is kept here: every paid run reads the
// key's usage before it starts, refuses to start when its cap doesn't fit (above the batch's
// cap, or into the reserve still held), holds a rough cost before every send and stops at the
// cap, reads the usage again when it ends and appends one row to
// `docs/evaluations/story-quality.md`, "Budget ledger". This plan itself spends nothing.

/// Where the batch's caps and reserves are named.
const budgetFile = 'test/eval/story_quality/budget.json';

/// Where the ledger's rows go.
const ledgerFile = 'docs/evaluations/story-quality.md';

/// The heading the ledger's table stands under.
const ledgerHeading = '## Budget ledger';

/// The batch's budget as `budget.json` names it.
final class BatchBudget {
  BatchBudget(
      {required this.batchCapUsd,
      required this.keyCreditUsd,
      this.keyUsageAtApprovalUsd,
      required Map<String, double> rounds,
      required Map<String, double> reserves})
      : rounds = Map.unmodifiable(rounds),
        reserves = Map.unmodifiable(reserves);

  factory BatchBudget.load([String file = budgetFile]) {
    final json =
        jsonDecode(File(file).readAsStringSync()) as Map<String, Object?>;
    return BatchBudget(
      batchCapUsd: (json['batchCapUsd']! as num).toDouble(),
      keyCreditUsd: (json['keyCreditUsd']! as num).toDouble(),
      keyUsageAtApprovalUsd:
          (json['keyUsageAtApprovalUsd'] as num?)?.toDouble(),
      rounds: {
        for (final MapEntry(:key, :value)
            in (json['rounds']! as Map<String, Object?>).entries)
          key: (value! as num).toDouble(),
      },
      reserves: {
        for (final MapEntry(:key, :value)
            in (json['reserves']! as Map<String, Object?>).entries)
          key: ((value! as Map<String, Object?>)['usd']! as num).toDouble(),
      },
    );
  }

  /// The whole batch's cap.
  final double batchCapUsd;

  /// What the key held when the batch was approved.
  final double keyCreditUsd;

  /// What the key had used in all its time when it held [keyCreditUsd]; null until it is
  /// recorded (round 0, before its first send). A key's usage counts every earlier batch, so
  /// the credit less the usage is only a balance from this mark on.
  final double? keyUsageAtApprovalUsd;

  /// Plan id → that plan's cap.
  final Map<String, double> rounds;

  /// Reserve name → what is held for it.
  final Map<String, double> reserves;

  /// The reserve still held: every reserve but the [released] ones.
  double reserveHeld({Set<String> released = const {}}) => reserves.entries
      .where((e) => !released.contains(e.key))
      .fold(0, (sum, e) => sum + e.value);
}

/// A run that may not start: its cap doesn't fit. Nothing was sent.
final class RunRefused implements Exception {
  const RunRefused(this.reason);

  final String reason;

  @override
  String toString() => 'RunRefused: $reason';
}

/// A send the run's cap doesn't cover any more. Nothing more is sent; what came back is kept.
final class CapReached implements Exception {
  const CapReached(this.capUsd, this.spentUsd);

  final double capUsd, spentUsd;

  @override
  String toString() =>
      'CapReached: ${_usd(spentUsd)} of ${_usd(capUsd)} spent or held';
}

/// One row of the ledger.
final class LedgerRow {
  const LedgerRow({
    required this.date,
    required this.plan,
    required this.round,
    required this.capUsd,
    required this.spentUsd,
    required this.balanceLeftUsd,
    this.note = '',
  });

  /// `2026-12-26`.
  final String date;
  final String plan, round;
  final double capUsd, spentUsd;

  /// The key's balance after the run; null when the key can't say.
  final double? balanceLeftUsd;
  final String note;

  String get markdown => '| $date | $plan | $round | ${_usd(capUsd)} | '
      '${_usd(spentUsd)} | ${balanceLeftUsd == null ? 'unknown' : _usd(balanceLeftUsd!)} | '
      '${note.replaceAll('|', '/')} |';
}

String _usd(double usd) => usd.toStringAsFixed(4);

/// The header of the ledger's table.
const ledgerTableHeader =
    '| Date | Plan | Round | Cap USD | Spent USD | Key balance left USD | Note |\n'
    '| --- | --- | --- | ---: | ---: | ---: | --- |';

/// The heading of the Anthropic credit's own table: runs paid from the owner's Anthropic API
/// credit, not from the eval key, so they never count against the batch's cap.
const anthropicLedgerHeading = '## Anthropic credit ledger';

/// Appends [row] to the table under [under] (the batch's [ledgerHeading]) in [file]; the
/// heading and the table's header must be there (a ledger that can't be written is an error,
/// not a skipped row).
void appendLedgerRow(LedgerRow row,
    {String file = ledgerFile, String under = ledgerHeading}) {
  final ledgerHeading = under;
  final lines = File(file).readAsStringSync().split('\n');
  final heading = lines.indexWhere((l) => l.trim() == ledgerHeading);
  if (heading < 0) throw StateError('$file: no "$ledgerHeading"');
  var at = -1;
  for (var i = heading + 1; i < lines.length; i++) {
    if (lines[i].startsWith('## ')) break;
    if (lines[i].startsWith('|')) at = i;
  }
  if (at < 0) throw StateError('$file: no table under "$ledgerHeading"');
  lines.insert(at + 1, row.markdown);
  File(file).writeAsStringSync(lines.join('\n'));
}

/// The ledger's rows in [file], as written (without the header).
List<String> ledgerRows({String file = ledgerFile}) {
  final lines = File(file).readAsStringSync().split('\n');
  final heading = lines.indexWhere((l) => l.trim() == ledgerHeading);
  if (heading < 0) return const [];
  final table = <String>[];
  for (var i = heading + 1; i < lines.length; i++) {
    if (lines[i].startsWith('## ')) break;
    if (lines[i].startsWith('|')) table.add(lines[i]);
  }
  return table.length <= 2 ? const [] : table.sublist(2);
}

/// What the batch has spent so far by the ledger: the sum of its rows' "Spent USD"; with
/// [plan], of that plan's rows only.
double ledgerSpent({String file = ledgerFile, String? plan}) =>
    ledgerRows(file: file).fold(0, (sum, row) {
      final cells = row.split('|');
      if (plan != null && (cells.length < 3 || cells[2].trim() != plan)) {
        return sum;
      }
      return sum +
          (cells.length > 5 ? double.tryParse(cells[5].trim()) ?? 0 : 0);
    });

/// The key's balance by [info]: its own remaining limit, or else [keyCreditUsd] less what it
/// has used since it held that credit ([keyUsageAtCreditUsd]: the key's usage counts all its
/// time, earlier batches included); null when neither is known.
double? balanceOf(KeyInfo info,
        {double? keyCreditUsd, double? keyUsageAtCreditUsd}) =>
    info.remainingUsd ??
    (keyCreditUsd == null || keyUsageAtCreditUsd == null
        ? null
        : keyCreditUsd - (info.usageUsd - keyUsageAtCreditUsd));

/// One paid run's budget: [start] it, [hold] before every send, [settle] after it, [finish] it.
final class RunBudget {
  RunBudget._(
      this.plan,
      this.round,
      this.capUsd,
      this._keyStatus,
      this._keyCreditUsd,
      this._keyUsageAtCreditUsd,
      this._usageBefore,
      this._now);

  /// A budget that asks no key and writes no row: for dry runs on fake answers.
  RunBudget.dryRun(
      {this.plan = 'dry-run', this.round = 'dry-run', this.capUsd = 1})
      : _keyStatus = null,
        _keyCreditUsd = null,
        _keyUsageAtCreditUsd = null,
        _usageBefore = 0,
        _now = DateTime.now;

  /// Reads the key's usage and starts the run, or refuses ([RunRefused]) when:
  /// - the cap is not positive, or [estimateUsd] is above it;
  /// - the cap and what the batch has already spent ([spentSoFarUsd], the ledger's sum) are
  ///   above the batch's cap ([batchCapUsd]);
  /// - the key's balance can't be read, or the run would take it below the reserve still held
  ///   ([reserveHeldUsd]).
  static Future<RunBudget> start({
    required String plan,
    required String round,
    required double capUsd,
    required Future<KeyInfo> Function() keyStatus,
    double? estimateUsd,
    double batchCapUsd = double.infinity,
    double spentSoFarUsd = 0,
    double reserveHeldUsd = 0,
    double? keyCreditUsd,
    double? keyUsageAtCreditUsd,
    DateTime Function() now = DateTime.now,
  }) async {
    if (capUsd <= 0) throw RunRefused('the cap of $plan is ${_usd(capUsd)}');
    if (estimateUsd != null && estimateUsd > capUsd) {
      throw RunRefused(
          'the run is estimated at ${_usd(estimateUsd)}, above its '
          'cap of ${_usd(capUsd)}');
    }
    if (spentSoFarUsd + capUsd > batchCapUsd + 1e-9) {
      throw RunRefused(
          '${_usd(spentSoFarUsd)} spent so far plus this run\'s cap '
          'of ${_usd(capUsd)} is above the batch\'s cap of ${_usd(batchCapUsd)}');
    }
    final info = await keyStatus();
    final balance = balanceOf(info,
        keyCreditUsd: keyCreditUsd, keyUsageAtCreditUsd: keyUsageAtCreditUsd);
    if (balance == null) {
      throw const RunRefused('the key\'s balance can\'t be read: it reports no '
          'remaining limit, and no usage at the time of its credit is recorded');
    }
    if (balance - capUsd < reserveHeldUsd - 1e-9) {
      throw RunRefused('the key holds ${_usd(balance)}; this run\'s cap of '
          '${_usd(capUsd)} would take it below the reserve of '
          '${_usd(reserveHeldUsd)} still held');
    }
    return RunBudget._(plan, round, capUsd, keyStatus, keyCreditUsd,
        keyUsageAtCreditUsd, info.usageUsd, now);
  }

  final String plan, round;
  final double capUsd;
  final Future<KeyInfo> Function()? _keyStatus;
  final double? _keyCreditUsd, _keyUsageAtCreditUsd;
  final double _usageBefore;
  final DateTime Function() _now;
  double _spent = 0, _held = 0;

  /// What the run's sends cost so far, as the provider reported per send.
  double get spentUsd => _spent;

  /// Holds [reserveUsd] for a send about to go, or throws [CapReached] when the cap doesn't
  /// cover it: the run stops at its cap.
  void hold(double reserveUsd) {
    if (_spent + _held + reserveUsd > capUsd + 1e-9) {
      throw CapReached(capUsd, _spent + _held);
    }
    _held += reserveUsd;
  }

  /// Settles a send: gives back its [reserveUsd] and counts its [costUsd].
  void settle(double reserveUsd, double costUsd) {
    _held -= reserveUsd;
    if (_held < 0) _held = 0;
    _spent += costUsd;
  }

  /// Reads the key's usage again and returns the run's row: spent is what the key's usage rose
  /// by (the key's own count; other runs on the same key in the same minutes are in it), with
  /// the sends' own sum in the note when the two differ by more than a cent.
  Future<LedgerRow> finish({String note = ''}) async {
    final status = _keyStatus;
    KeyInfo? info;
    var unread = false;
    if (status != null) {
      // A run that spent must leave its row, also when the key can't be read at the end: the
      // sends' own sum is then the row's number.
      try {
        info = await status();
      } on Object {
        unread = true;
      }
    }
    final byKey = info == null ? _spent : info.usageUsd - _usageBefore;
    final differs = (byKey - _spent).abs() > 0.01;
    final now = _now().toUtc();
    return LedgerRow(
      date: '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}',
      plan: plan,
      round: round,
      capUsd: capUsd,
      spentUsd: byKey,
      balanceLeftUsd: info == null
          ? null
          : balanceOf(info,
              keyCreditUsd: _keyCreditUsd,
              keyUsageAtCreditUsd: _keyUsageAtCreditUsd),
      note: [
        if (note.isNotEmpty) note,
        if (unread)
          'the key could not be read at the end: spent is the sends\' own sum',
        if (differs) 'the sends\' own sum: ${_usd(_spent)}',
      ].join('; '),
    );
  }
}

/// Starts a paid run of [plan] the way every plan of the batch does: its cap from
/// `budget.json` ([budget]), what the batch has spent from the ledger ([file]), the reserves
/// still held (all but the [released] ones). The run's cap is what the plan has left: its cap
/// less its own earlier rows, so a plan that runs in parts or is resumed can't spend its cap
/// twice. Refuses ([RunRefused]) a plan without a cap there, or with nothing left.
Future<RunBudget> startPlanRun({
  required String plan,
  required String round,
  required Future<KeyInfo> Function() keyStatus,
  double? estimateUsd,
  Set<String> released = const {},
  BatchBudget? budget,
  String file = ledgerFile,
  DateTime Function() now = DateTime.now,
}) async {
  final batch = budget ?? BatchBudget.load();
  final cap = batch.rounds[plan];
  if (cap == null) {
    throw RunRefused('$plan has no cap in $budgetFile');
  }
  final spentByPlan = ledgerSpent(file: file, plan: plan);
  final left = cap - spentByPlan;
  if (cap > 0 && left <= 1e-9) {
    throw RunRefused('$plan has spent ${_usd(spentByPlan)} of its cap of '
        '${_usd(cap)}: nothing is left');
  }
  // Every other plan's unspent cap stays out of reach: what counts against the batch's cap
  // is what the batch spent and this run's own share.
  return RunBudget.start(
    plan: plan,
    round: round,
    capUsd: left,
    keyStatus: keyStatus,
    estimateUsd: estimateUsd,
    batchCapUsd: batch.batchCapUsd,
    spentSoFarUsd: ledgerSpent(file: file),
    reserveHeldUsd: batch.reserveHeld(released: released),
    keyCreditUsd: batch.keyCreditUsd,
    keyUsageAtCreditUsd: batch.keyUsageAtApprovalUsd,
    now: now,
  );
}
