// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'glyph.dart';

import '../l10n/app_localizations.dart';

/// A multiplication of two factors from 3 to 9, asked in words ("What is seven times eight?").
final class ParentGateQuestion {
  const ParentGateQuestion(this.first, this.second);

  /// The smallest and the largest factor.
  static const minFactor = 3, maxFactor = 9;

  /// A random question; never [previous] again.
  factory ParentGateQuestion.random(Random random,
      {ParentGateQuestion? previous}) {
    while (true) {
      int factor() => minFactor + random.nextInt(maxFactor - minFactor + 1);
      final question = ParentGateQuestion(factor(), factor());
      if (previous == null ||
          question.first != previous.first ||
          question.second != previous.second) {
        return question;
      }
    }
  }

  final int first;
  final int second;

  int get answer => first * second;

  /// The question in [l10n]'s language, the factors as words.
  String text(AppLocalizations l10n) =>
      l10n.parentGateQuestion(_word(l10n, first), _word(l10n, second));

  static String _word(AppLocalizations l10n, int n) => switch (n) {
        3 => l10n.parentGateNumber3,
        4 => l10n.parentGateNumber4,
        5 => l10n.parentGateNumber5,
        6 => l10n.parentGateNumber6,
        7 => l10n.parentGateNumber7,
        8 => l10n.parentGateNumber8,
        9 => l10n.parentGateNumber9,
        _ => '$n',
      };
}

/// The parent gate (plan audience-setting, Decision 8; "Parent gate as a code or a maths
/// question", owner 2026-12-17): a dialog with an adult wording and a multiplication asked in
/// words ([ParentGateQuestion], factors 3 to 9 at random), answered on a number pad. Returns true
/// once the right answer was confirmed, false if the dialog was closed. After
/// [ParentGateDialog.triesPerQuestion] wrong answers a new question replaces the old one.
///
/// [action] says what the grown-up is about to allow (e.g. "Delete this drawing?"); [detail],
/// if given, what else they should know (e.g. who uses what is about to be deleted, key
/// `parentGateDetail`).
Future<bool> confirmByParent(BuildContext context,
    {required String action, String? detail}) async {
  Widget dialog(BuildContext _) =>
      ParentGateDialog(action: action, detail: detail);
  final look = Theme.of(context).extension<ParentGateLook>();
  final confirmed = look != null
      ? await look.show(context, dialog)
      : await showDialog<bool>(context: context, builder: dialog);
  return confirmed ?? false;
}

/// How the app's look draws the parent gate (plan design-settings-theater, T2): `lib/core`
/// imports no module, so the gate takes the look through Material's theme, like [GlyphLook].
/// The module `themes` puts this into the `ThemeData` it builds from the preset: the gate then
/// sits on the look's dialog paper with the look's "Cancel". A theme without it (a plain test
/// app) shows Material's dialog and buttons.
@immutable
class ParentGateLook extends ThemeExtension<ParentGateLook> {
  const ParentGateLook(
      {required this.show, required this.frame, required this.button});

  /// Opens the gate's dialog in the look of the place it is opened from.
  final Future<bool?> Function(BuildContext context, WidgetBuilder builder)
      show;

  /// The dialog's paper with its [title] around [child] (which the paper scrolls where the
  /// screen is too short); [wide]: the pad lies beside the texts (a phone held sideways).
  final Widget Function(BuildContext context,
      {required Key key,
      required String title,
      required Widget child,
      required bool wide}) frame;

  /// A labelled action beside the pad ("Cancel"). The pad's keys stay Material's keys in the
  /// look's theme: one grid of equal squares.
  final Widget Function(BuildContext context,
      {required Key key,
      required String label,
      required VoidCallback? onPressed}) button;

  @override
  ParentGateLook copyWith() => this;

  @override
  ParentGateLook lerp(ParentGateLook? other, double t) =>
      t < 0.5 ? this : other ?? this;
}

/// The parent gate's dialog ([confirmByParent]); public for tests, which read its question.
///
/// As it opens with a short action and no detail, every question fits without scrolling on phones
/// and tablets, portrait and landscape, in German and English, with every key at least 48 px
/// (`test/core/parent_gate_test.dart` checks all 49). A long [detail] or the note after a wrong
/// answer can still need a little scrolling on a short screen; the content scrolls then.
class ParentGateDialog extends StatefulWidget {
  const ParentGateDialog(
      {super.key, required this.action, this.detail, this.random});

  final String action;
  final String? detail;

  /// Where the factors come from; null: a new [Random].
  final Random? random;

  /// Wrong answers before a new question.
  static const triesPerQuestion = 3;

  /// The most digits an answer has (9 × 9 = 81).
  static const maxDigits = 2;

  @override
  State<ParentGateDialog> createState() => ParentGateDialogState();
}

/// What the parent gate says under the answer.
enum _Note { none, wrong, newQuestion }

class ParentGateDialogState extends State<ParentGateDialog> {
  late final Random _random = widget.random ?? Random();
  late ParentGateQuestion _question = ParentGateQuestion.random(_random);
  String _typed = '';
  int _wrong = 0;
  _Note _note = _Note.none;

  /// The question asked now (tests answer it).
  @visibleForTesting
  ParentGateQuestion get question => _question;

  /// A screen less high than this (a phone in landscape) puts the number pad beside the texts.
  static const _shortScreen = 560.0;

  /// A screen at least this wide and less high than [_tallScreen] (a tablet held sideways)
  /// puts the pad beside the texts too.
  static const _wideScreen = 1000.0;
  static const _tallScreen = 900.0;

  void _digit(int d) {
    if (_typed.length >= ParentGateDialog.maxDigits) return;
    setState(() {
      _typed += '$d';
      _note = _Note.none;
    });
  }

  void _delete() {
    if (_typed.isEmpty) return;
    setState(() => _typed = _typed.substring(0, _typed.length - 1));
  }

  void _confirm() {
    if (_typed.isEmpty) return;
    if (int.parse(_typed) == _question.answer) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _typed = '';
      _wrong++;
      if (_wrong >= ParentGateDialog.triesPerQuestion) {
        _wrong = 0;
        _question = ParentGateQuestion.random(_random, previous: _question);
        _note = _Note.newQuestion;
      } else {
        _note = _Note.wrong;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final height =
        media.size.height - media.padding.vertical - media.viewInsets.bottom;
    // A phone in landscape: the pad beside the texts, four keys a row (as the hold button
    // before it, plan exploration-fixes, U23). So also a wide tablet held sideways that is
    // not high enough for the column (1280 × 800: the pad and "Cancel" fell below the paper's
    // edge on the Android tablet emulator, plan design-settings-theater).
    final short = height < _shortScreen ||
        (media.size.width >= _wideScreen && height < _tallScreen);
    final gap = short ? 6.0 : 12.0;
    final note = switch (_note) {
      _Note.none => null,
      _Note.wrong => l10n.parentGateWrong,
      _Note.newQuestion => l10n.parentGateNewQuestion,
    };
    final look = theme.extension<ParentGateLook>();
    void leave() => Navigator.of(context).pop(false);
    final cancel = look != null
        ? look.button(context,
            key: const ValueKey('parentGateCancel'),
            label: l10n.cancel,
            onPressed: leave)
        : TextButton(
            key: const ValueKey('parentGateCancel'),
            onPressed: leave,
            child: Text(l10n.cancel),
          );
    final answer = Semantics(
      label: l10n.parentGateAnswerLabel,
      value: _typed,
      liveRegion: true,
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('parentGateAnswer'),
        constraints: BoxConstraints(minWidth: 120, minHeight: short ? 48 : 56),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outline, width: 2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(_typed.isEmpty ? '?' : _typed,
            style: theme.textTheme.headlineMedium?.copyWith(
                color: _typed.isEmpty ? theme.colorScheme.outline : null)),
      ),
    );
    final texts = [
      Text(widget.action, style: theme.textTheme.titleMedium),
      if (widget.detail case final detail?) ...[
        const SizedBox(height: 8),
        Text(detail,
            key: const ValueKey('parentGateDetail'),
            style: theme.textTheme.bodyLarge),
      ],
      SizedBox(height: gap),
      Text(l10n.parentGateHint, textAlign: TextAlign.center),
      SizedBox(height: gap),
      Text(_question.text(l10n),
          key: const ValueKey('parentGateQuestion'),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge),
      SizedBox(height: gap),
      // A short screen: Cancel beside the answer, not in a row of its own, so that a
      // question wrapped to two lines (German, "Wie viel ist sieben mal sieben?") still fits
      // a small phone in landscape without scrolling.
      // At a large text size both have no room in one line: the answer goes below.
      if (short && media.textScaler.scale(10) > 13)
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceAround,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [cancel, answer],
          ),
        )
      else if (short)
        Row(children: [
          cancel,
          const SizedBox(width: 8),
          Expanded(child: Center(child: answer)),
        ])
      else
        answer,
      if (note != null) ...[
        const SizedBox(height: 8),
        Text(note,
            key: const ValueKey('parentGateNote'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.error)),
      ],
    ];
    final pad = _NumberPad(
      columns: short ? 4 : 3,
      keySize: short ? 48 : 64,
      canConfirm: _typed.isNotEmpty,
      onDigit: _digit,
      onDelete: _delete,
      onConfirm: _confirm,
    );
    final content = short
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Column(mainAxisSize: MainAxisSize.min, children: texts),
              ),
              const SizedBox(width: 20),
              pad,
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [...texts, const SizedBox(height: 16), pad],
          );
    if (look != null) {
      return look.frame(
        context,
        key: const ValueKey('parentGate'),
        title: l10n.parentGateTitle,
        wide: short,
        child: short
            ? content
            : Column(mainAxisSize: MainAxisSize.min, children: [
                content,
                const SizedBox(height: 12),
                Align(alignment: AlignmentDirectional.centerEnd, child: cancel),
              ]),
      );
    }
    return AlertDialog(
      key: const ValueKey('parentGate'),
      // A short screen: less margin, and Cancel beside the answer instead of its own row.
      insetPadding: short
          ? const EdgeInsets.symmetric(horizontal: 24, vertical: 12)
          : null,
      title: Text(l10n.parentGateTitle),
      content: SingleChildScrollView(child: content),
      actions: short ? null : [cancel],
    );
  }
}

/// The digits 1–9 and 0, a delete key and OK, as big keys in [columns] columns (keys
/// `parentGateDigit<d>`, `parentGateDelete`, `parentGateConfirm`).
class _NumberPad extends StatelessWidget {
  const _NumberPad({
    required this.columns,
    required this.keySize,
    required this.canConfirm,
    required this.onDigit,
    required this.onDelete,
    required this.onConfirm,
  });

  final int columns;
  final double keySize;
  final bool canConfirm;
  final ValueChanged<int> onDigit;
  final VoidCallback onDelete;
  final VoidCallback onConfirm;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget sized(Widget child) =>
        SizedBox.square(dimension: keySize, child: child);
    final style = FilledButton.styleFrom(
        padding: EdgeInsets.zero, minimumSize: Size.square(keySize));
    Widget digit(int d) => sized(FilledButton.tonal(
          key: ValueKey('parentGateDigit$d'),
          style: style,
          onPressed: () => onDigit(d),
          child: FittedBox(
              child: Text('$d', style: const TextStyle(fontSize: 28))),
        ));
    return SizedBox(
      width: columns * keySize + (columns - 1) * _gap,
      child: Wrap(spacing: _gap, runSpacing: _gap, children: [
        for (final d in const [1, 2, 3, 4, 5, 6, 7, 8, 9]) digit(d),
        sized(IconButton.outlined(
          key: const ValueKey('parentGateDelete'),
          tooltip: l10n.parentGateDelete,
          iconSize: 28,
          onPressed: onDelete,
          icon: const Glyph(GlyphId.backspace),
        )),
        digit(0),
        sized(FilledButton(
          key: const ValueKey('parentGateConfirm'),
          style: style,
          onPressed: canConfirm ? onConfirm : null,
          child: FittedBox(child: Text(l10n.parentGateOk)),
        )),
      ]),
    );
  }
}
