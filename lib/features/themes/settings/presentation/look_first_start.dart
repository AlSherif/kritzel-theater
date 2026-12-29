// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../components/components.dart';
import '../../definitions/definitions.dart';
import 'preset_card.dart';

/// The first-start question "Who is the app for?" (plan look-setting, T1; design system
/// section 2): the heading written with the pen tip, the four looks as cards, each in its own
/// look with its logo drawn in one after the other, the hint that the choice sets the look
/// and who the stories are written for, and "Later", which keeps the look as it is (the
/// kids'). A tap picks: the whole app changes at once, the choice is saved and the
/// question is marked as answered ([LookMemoryNotifier.finishFirstStart]), so it is never
/// shown again. Anyone holding the device may answer (Decision 2: the first start is a
/// parent's moment); afterwards the look is changed in the settings.
///
/// The shell decides whether it is shown ([LookMemory.firstStartDue]) and what comes after
/// it: the picked look stays noted ([LookMemory.firstStartLook]) until the shell has set the
/// story audience that goes with it (owner, 2026-12-29; `themes` knows no audience).
class LookFirstStart extends ConsumerStatefulWidget {
  const LookFirstStart({super.key, this.onChosen});

  /// Called once the family answered: with the look picked, or null for "Later".
  final ValueChanged<PresetId?>? onChosen;

  @override
  ConsumerState<LookFirstStart> createState() => _LookFirstStartState();
}

class _LookFirstStartState extends ConsumerState<LookFirstStart>
    with SingleTickerProviderStateMixin {
  /// One step per card: card i starts drawing once the clock passed step i.
  static const _step = Duration(milliseconds: 320);
  static const _cards = 4;

  late final AnimationController _clock =
      AnimationController(vsync: this, duration: _step * _cards)..forward();
  var _answered = false;

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// The app changes at once; the question counts as answered once the picked look is saved.
  /// A look that could not be saved falls back (the notifier's rule), and the question stays.
  Future<void> _answer(PresetId? preset) async {
    if (_answered) return;
    _answered = true;
    final notes = ref.read(lookMemoryProvider.notifier);
    final onChosen = widget.onChosen;
    if (preset != null) {
      final looks = ref.read(lookChoiceProvider.notifier);
      try {
        await looks
            .choose(ref.read(lookChoiceProvider).copyWith(preset: preset));
      } on Object catch (error, stack) {
        FlutterError.reportError(FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'themes',
          context: ErrorDescription('while saving the look'),
        ));
        _answered = false;
        return;
      }
    }
    reportLookSave(notes.finishFirstStart(picked: preset), 'the first start');
    onChosen?.call(preset);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final k = componentScaleOf(context);
    final presets =
        ref.watch(lookCatalogProvider).value?.presets ?? const <LookPreset>[];
    final still = MediaQuery.disableAnimationsOf(context) ||
        ref.watch(lookChoiceProvider.select((c) => c.lessMotion));
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    // what a card needs at least: its two lines of name, its caption and room for the logo
    final minTile = 96 + 48 * textScale * math.min(k, 1.4);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PaperGround(
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(12 * k, 8, 12 * k, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ScreenHeading(l10n.lookFirstStartTitle,
                    key: const ValueKey('lookFirstStartHeading'),
                    screenId: 'lookFirstStart',
                    pictures: true,
                    penTip: true,
                    leading: const SizedBox.shrink()),
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    final wide = box.maxWidth > box.maxHeight * 1.25 &&
                        box.maxWidth >= 560;
                    final rows = wide ? 1 : 2;
                    final hintStyle = theme.textTheme.bodyLarge!;
                    final width =
                        math.min(box.maxWidth, (wide ? 1040 : 560) * k);
                    // two sentences read best in lines of a hand's width, also on a
                    // tablet; what the hint takes at that width
                    final hintWidth = math.min(
                        width, (hintStyle.fontSize ?? 16) * textScale * 36);
                    final hint = TextPainter(
                      text: TextSpan(
                          text: l10n.lookFirstStartHint, style: hintStyle),
                      textAlign: TextAlign.center,
                      textDirection: Directionality.of(context),
                      textScaler: MediaQuery.textScalerOf(context),
                    )..layout(maxWidth: hintWidth);
                    final hintRoom = hint.height + 12;
                    hint.dispose();
                    final fits = (box.maxHeight -
                            hintRoom -
                            PresetGrid.gap * (rows - 1)) /
                        rows;
                    final tileHeight = fits
                        .clamp(minTile, math.max(minTile, 300 * k))
                        .toDouble();
                    return SingleChildScrollView(
                      child: Center(
                        child: SizedBox(
                          width: width,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: SizedBox(
                                  width: hintWidth,
                                  child: Text(l10n.lookFirstStartHint,
                                      textAlign: TextAlign.center,
                                      style: hintStyle),
                                ),
                              ),
                              AnimatedBuilder(
                                animation: _clock,
                                builder: (context, _) => PresetGrid(
                                  presets: presets,
                                  width: width,
                                  tileHeight: tileHeight,
                                  wide: wide,
                                  card: (i, preset) => PresetCard(
                                    key: ValueKey('lookPreset-${preset.id.id}'),
                                    preset: preset,
                                    drawsIn: true,
                                    started: still ||
                                        _clock.value * _cards >=
                                            math.min(i, _cards - 1),
                                    onTap: () => _answer(preset.id),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                Center(
                  child: KritzelButton(
                    key: const ValueKey('lookFirstStartLater'),
                    label: l10n.lookFirstStartLater,
                    rank: ActionRank.secondary,
                    onPressed: () => _answer(null),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
