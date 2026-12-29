// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../playwright/playwright.dart' show WriteProgress;
import 'playbill_controller.dart';
import 'playbill_text.dart';
import 'writing_widgets.dart' show writingButtonHeight;

/// The playbill (plan playbill; owner, 2026-12-26: "write it slowly in the theme heading style,
/// add some more text, like input or something else that fits, if it takes longer"): what the
/// family reads while a story is written. At once the [message] and the family's own material
/// ([brief]: the figures' names, the tone and genre); then, as the writer's [steps] arrive, the
/// story's title and its first line, written out; and whenever it has been quiet for a while,
/// one more fitting text ([PlaybillController] has the timing). [Playbill.changing] is a change
/// round's: the title the story already has, nothing else.
///
/// Only the texts: [PlaybillCover] lays it over a screen with "Stop". It ends when its caller
/// takes it away, at once. One live region: the screen reader hears each text once, when it is
/// complete.
class Playbill extends StatefulWidget {
  const Playbill(
      {super.key,
      required this.steps,
      this.brief = PlaybillBrief.none,
      this.message})
      : changing = false,
        title = null;

  /// A change round's: [title] is the story's title (null for a round that only restages).
  const Playbill.changing({super.key, this.title, this.message})
      : changing = true,
        steps = const [],
        brief = PlaybillBrief.none;

  /// The writer's steps so far, in the order they arrived (the caller's controller keeps
  /// them, so none is missed however late the playbill is built).
  final List<WriteProgress> steps;
  final PlaybillBrief brief;

  /// What is happening ("Writing your story…"), beside the spinner; null: neither.
  final String? message;

  final bool changing;
  final String? title;

  /// The most names the first line lists before "and others".
  static const mostNames = 4;

  @override
  State<Playbill> createState() => _PlaybillState();
}

class _PlaybillState extends State<Playbill>
    with SingleTickerProviderStateMixin {
  late PlaybillController _timing;
  late final Ticker _ticker;
  Duration _now = Duration.zero;
  var _fed = 0;
  var _shown = '';
  List<PlaybillEntry> _entries = const [];

  /// The texts the screen reader was told, and what it hears now.
  final _said = <String>{};
  var _saying = '';

  @override
  void initState() {
    super.initState();
    _start();
    _ticker = createTicker(_tick)..start();
  }

  void _start() {
    _timing = widget.changing
        ? PlaybillController.changing(title: widget.title)
        : PlaybillController(wish: widget.brief.wish);
    _fed = 0;
    _feed();
  }

  void _feed() {
    for (; _fed < widget.steps.length; _fed++) {
      _timing.add(widget.steps[_fed], _now);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timing.still = playbillIsStill(context);
    _read();
  }

  @override
  void didUpdateWidget(Playbill old) {
    super.didUpdateWidget(old);
    if (widget.changing != old.changing ||
        widget.title != old.title ||
        widget.steps.length < _fed) {
      // Another wait (a new write on the same screen): from the start.
      _ticker
        ..stop()
        ..start();
      _now = Duration.zero;
      _start();
      _timing.still = playbillIsStill(context);
    } else {
      _timing.wish = widget.brief.wish;
      _feed();
    }
    _read();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    _now = elapsed;
    if (_read()) setState(() {});
  }

  /// Reads what is due now; true when something started or was completed.
  bool _read() {
    final entries = _timing.entries(_now);
    final shown = [
      for (final e in entries) '${e.kind.name}${e.done <= _now ? '!' : ''}',
    ].join(',');
    _entries = entries;
    if (shown == _shown) return false;
    _shown = shown;
    return true;
  }

  String _names(AppLocalizations l10n, List<String> names) {
    if (names.length > Playbill.mostNames) {
      return l10n.playbillWith(
          l10n.playbillAndOthers(names.take(Playbill.mostNames).join(', ')));
    }
    if (names.length == 1) return l10n.playbillWith(names.single);
    return l10n.playbillWith(l10n.playbillNamesAnd(
        names.take(names.length - 1).join(', '), names.last));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final brief = widget.brief;
    final cards = [
      if (brief.tone case final tone?) tone.label(language),
      if (brief.genre case final genre?) genre.label(language),
    ].join(' · ');
    final lines = <Widget>[];
    // What is complete, in the order it stands: told to the screen reader once.
    final complete = <String>[];
    void gap() {
      if (lines.isNotEmpty) lines.add(const SizedBox(height: 12));
    }

    if (widget.message case final message?) {
      lines.add(ExcludeSemantics(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox.square(
              dimension: 40, child: CircularProgressIndicator(strokeWidth: 4)),
          const SizedBox(height: 12),
          Text(message,
              key: const ValueKey('playbillMessage'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium),
        ]),
      ));
      complete.add(message);
    }
    if (brief.names.isNotEmpty) {
      final text = _names(l10n, brief.names);
      gap();
      lines.add(PlaybillLine(text, key: const ValueKey('playbillNames')));
      complete.add(text);
    }
    if (cards.isNotEmpty) {
      gap();
      lines.add(PlaybillLine(cards, key: const ValueKey('playbillCards')));
      complete.add(cards);
    }
    for (final entry in _entries) {
      final (String text, String? lead) = switch (entry.kind) {
        PlaybillKind.title => (entry.text!, null),
        PlaybillKind.firstLine => (
            entry.text!,
            entry.speaker == null ? null : '${entry.speaker}: '
          ),
        PlaybillKind.wish => (l10n.playbillYouAsked(entry.text!), null),
        PlaybillKind.fact => (
            switch (entry.fact?.text(language)) {
              final fact? when fact.isNotEmpty => l10n.playbillDidYouKnow(fact),
              _ => '',
            },
            null
          ),
        PlaybillKind.stage => (l10n.playbillStage, null),
      };
      if (text.isEmpty) continue;
      final written = !widget.changing &&
          (entry.kind == PlaybillKind.title ||
              entry.kind == PlaybillKind.firstLine);
      gap();
      if (entry.kind == PlaybillKind.title) {
        lines.add(const SizedBox(height: 4));
      }
      lines.add(PlaybillLine(
        text,
        key: ValueKey('playbill-${entry.kind.name}'),
        style: entry.kind == PlaybillKind.title
            ? PlaybillStyle.heading
            : PlaybillStyle.body,
        writeOut: written,
        writing: entry.writing,
        lead: lead,
      ));
      if (entry.done <= _now) complete.add('${lead ?? ''}$text');
    }
    final fresh = [
      for (final text in complete)
        if (_said.add(text)) text,
    ];
    if (fresh.isNotEmpty) _saying = fresh.join(' ');
    return Semantics(
      key: const ValueKey('playbill'),
      container: true,
      liveRegion: true,
      label: _saying,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        alignment: Alignment.topCenter,
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: lines),
      ),
    );
  }
}

/// The playbill laid over a screen while the writer works (it takes the place of the plain
/// wait, `WritingBusy`, which the translation keeps): the [playbill] in the middle, scrolling
/// when it is longer than the room, and under it, always in view, "Stop waiting" ([onStop];
/// null: no button, for a wait that can't be stopped) with what happens to a story that still
/// arrives. Put it in a `Stack`.
class PlaybillCover extends StatelessWidget {
  const PlaybillCover(
      {super.key,
      required this.playbill,
      required this.onStop,
      this.stopKey = const ValueKey('writingStop')});

  final Playbill playbill;
  final VoidCallback? onStop;

  /// The key of "Stop waiting" (the one-tap screen's tests know its own).
  final Key stopKey;

  /// The widest the playbill's texts run.
  static const maxWidth = 560.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Positioned.fill(
      child: ColoredBox(
        key: const ValueKey('writingBusy'),
        color: theme.colorScheme.surface.withValues(alpha: 0.92),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      // The newest text stays in view.
                      reverse: true,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: playbill,
                    ),
                  ),
                  if (onStop != null) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      key: stopKey,
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, writingButtonHeight)),
                      onPressed: onStop,
                      icon: const Icon(Icons.close),
                      label: Text(l10n.makerStopWaiting),
                    ),
                    const SizedBox(height: 8),
                    Text(l10n.makerStopWaitingNote,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
