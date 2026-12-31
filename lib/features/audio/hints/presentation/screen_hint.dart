// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/glyph.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/screen_hints_use_case.dart';
import 'hint_providers.dart';
import 'hint_voice.dart';

/// A screen's spoken hint (plan screen-hints): a speaker button (48 dp, tooltip "Hear the hint
/// again") that speaks [text] in the narrator's voice and the app's language.
///
/// After the screen's first frame it plays [text] once by itself, the first time this screen
/// ([id]) opens on the device, while hints are on ([ScreenHints.playFirstTime]); with a [lead]
/// (e.g. the library's overview before its tab's hint), the lead's line comes first while it
/// wasn't heard either. A tap always plays the lead and the text again. The hint stops when its
/// route is covered (another screen, a dialog, a sheet), when the widget goes away, and when
/// dictation, a recording or a show takes the sound focus. A screen whose hint changes with its
/// step gives each step its own [id] (a new id plays once by itself too). When the voice turned
/// out unable to speak, the button shows a muted speaker with the tooltip "Hints can't be spoken
/// on this device", and a tap tries again.
class ScreenHint extends ConsumerStatefulWidget {
  const ScreenHint({super.key, required this.id, required this.text, this.lead})
      : assert(id != '');

  /// The screen's hint id (e.g. `home`, `scan.adjust`); remembered once heard.
  final String id;

  /// One or two short sentences, in the app's language.
  final String text;

  /// A line spoken before [text] (its own id, remembered on its own).
  final HintLine? lead;

  @override
  ConsumerState<ScreenHint> createState() => _ScreenHintState();
}

class _ScreenHintState extends ConsumerState<ScreenHint> {
  late final ScreenHints _hints = ref.read(screenHintsProvider);

  /// The route is the top one: a covered screen doesn't speak.
  var _shown = true;

  List<HintLine> _linesOf(ScreenHint hint) =>
      [if (hint.lead case final lead?) lead, HintLine(hint.id, hint.text)];

  List<HintLine> get _lines => _linesOf(widget);

  String get _language =>
      hintLanguageFor(Localizations.localeOf(context).languageCode);

  @override
  void initState() {
    super.initState();
    _playFirstTimeAfterFrame();
  }

  void _playFirstTimeAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final lines = _lines;
      unawaited(_hints
          .playFirstTime(lines, _language,
              shown: () => mounted && _shown && widget.id == lines.last.id)
          .then((_) => _refresh()));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shown = ModalRoute.of(context)?.isCurrent ?? true;
    if (!_shown) unawaited(_hints.stop(_lines));
  }

  @override
  void didUpdateWidget(ScreenHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id == widget.id && oldWidget.lead?.id == widget.lead?.id) {
      return;
    }
    unawaited(_hints.stop(_linesOf(oldWidget)));
    _playFirstTimeAfterFrame();
  }

  @override
  void dispose() {
    unawaited(_hints.stop(_lines));
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _play() async {
    await _hints.play(_lines, _language);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canSpeak = _hints.canSpeak;
    return IconButton(
      key: ValueKey('hint-${widget.id}'),
      tooltip: canSpeak ? l10n.hintAgain : l10n.hintUnavailable,
      iconSize: 32,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      // Still a tap after a failure: the voice may only have been late.
      onPressed: () => unawaited(_play()),
      icon: Glyph(canSpeak ? GlyphId.speaker : GlyphId.speakerOff, size: 32),
    );
  }
}
