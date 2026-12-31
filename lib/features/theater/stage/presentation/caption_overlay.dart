// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:kritzel_theater/core/pausable_timer.dart';
import 'package:material_ui/material_ui.dart';

import '../../effects/effects.dart';
import '../domain/caption_rules.dart';
import '../domain/stage_port.dart';
import '../domain/stage_style.dart';
import 'caption_stage.dart';
import 'stage_dress.dart';

/// What the caption overlay laid out last (tests and the probe): the plate's or the bubble's
/// rectangle in the overlay, the lines of the page shown, which page of how many, the tone,
/// how opaque the fill is on the picture, and for a bubble the place it took.
@immutable
final class CaptionLayout {
  const CaptionLayout({
    required this.plate,
    required this.lines,
    required this.page,
    required this.pages,
    required this.tone,
    required this.fill,
    this.spot,
    this.tailTip,
  });

  final Rect plate;
  final int lines, page, pages;
  final CaptionLight tone;
  final double fill;

  /// The bubble's place; null for a subtitle.
  final BubbleSpot? spot;

  /// Where the bubble's tail ends, in the overlay; null for a subtitle or a bubble without one.
  final Offset? tailTip;

  @override
  String toString() =>
      'CaptionLayout($plate, $lines lines, page ${page + 1} of '
      '$pages, ${tone.name}, fill $fill${spot == null ? '' : ', ${spot!.name}'})';
}

/// Keeps what the caption overlay laid out last, for tests and the probe. Not a listenable:
/// it is written while the overlay builds.
final class CaptionLayoutHolder {
  CaptionLayout? value;
}

/// The caption of the line being spoken (plan design-settings-theater, "Captions and speech
/// bubbles"). It fills the screen's stack, not the stage box, so a subtitle can hang in the
/// black frame under the picture; [stageBox] is where the stage lies in it. Nothing is shown
/// while there is no caption. Who draws the plate, the bubble and the letters is the
/// [StageDress]'s; this overlay decides size, pages, tone and place:
///
/// - *Subtitle* ([CaptionStyle.band]; always for the narrator, an off-stage speaker and a
///   speaker who just left): as wide as its text, at most 20 units of text (a unit is the
///   caption font size, 5 % of the stage height) and two lines, the lines balanced. A role's
///   line starts with its name, underlined; the narrator's has none. It hangs under the
///   picture where the black frame below is high enough, else it lies on the picture's lower
///   edge ([subtitleTop]); what lies on black is drawn solid.
/// - *Bubble* ([CaptionStyle.bubble]): at most 14 units wide and three lines, no name, at the
///   place beside its speaker that covers the least of the figures on stage ([bubblePlace]),
///   chosen when a line or a page starts and kept while the speaker moves less than the
///   bubble's width; its tail aims at the speaker's mouth, else its head, and ends short of
///   the figure ([tailTip]). It stays inside the stage box.
/// - A longer line is shown in pages ([captionPages]), each for its share of the line's
///   expected length ([Caption.length]); nothing is ever cut.
/// - The [background]: see-through, solid or none ("Text only": outlined letters); the
///   device's high-contrast setting gives solid. The tone follows the scene's light
///   ([CaptionFacts.tone]).
///
/// The text counts the system text size up to 1.3 times. Captions never animate.
class CaptionOverlay extends StatefulWidget {
  const CaptionOverlay({
    super.key,
    required this.caption,
    required this.stageBox,
    this.style = CaptionStyle.band,
    this.background = CaptionBackground.soft,
    this.fontFamily,
    this.facts,
    this.dress = const PlainStageDress(),
    this.safe = EdgeInsets.zero,
    this.layout,
    this.paused,
  });

  final ValueListenable<Caption?> caption;

  /// Whether the show is held (plan player-pause): a long line's page doesn't turn meanwhile;
  /// null: never held.
  final ValueListenable<bool>? paused;

  /// Where the stage box lies in the overlay (logical pixels); the font scales with its height.
  final Rect stageBox;

  final CaptionStyle style;
  final CaptionBackground background;

  /// The caption font's family; null: the dress's own ("As the look").
  final String? fontFamily;

  /// The stage's facts (see `TheaterGame.captionFacts`); null: a day, the whole stage, nobody
  /// on it (every caption is a subtitle then). With facts a line shows once the stage has
  /// told its facts for it ([CaptionFacts.line]), a frame after it started.
  final ValueListenable<CaptionFacts>? facts;

  final StageDress dress;

  /// The screen's safe edges inside the overlay (a home indicator, a notch).
  final EdgeInsets safe;

  /// Gets what was laid out, whenever it is (tests and the probe).
  final CaptionLayoutHolder? layout;

  /// How much earlier than its share of the line's expected length a page turns: a voice may
  /// speak a little faster than expected, and a reader reads ahead of it.
  static const pageLead = 0.85;

  /// The most a subtitle's and a bubble's text is wide, in caption units, and their lines.
  static const subtitleUnits = 20.0;
  static const bubbleUnits = 14.0;
  static const subtitleLines = 2;
  static const bubbleLines = 3;

  @override
  State<CaptionOverlay> createState() => _CaptionOverlayState();
}

/// A page as measured: its text's box and lines at the balanced width.
typedef _Measured = ({double width, double height, int lines});

class _CaptionOverlayState extends State<CaptionOverlay> {
  /// What the pages were made for; they are made again when it changes.
  Object? _pagesFor;
  Caption? _pagesOf;
  List<String> _pages = const [''];

  /// Whether the subtitle shows its speaker's name: not where the name alone leaves no room
  /// for one letter of the line in the plate's lines (a cast name may be very long).
  bool _nameShown = true;
  final Map<int, _Measured> _measured = {};
  int _page = 0;
  PausableTimer? _turn;

  /// The bubble's place: chosen for a page, where its speaker stood then.
  BubbleSpot? _spot;
  Object? _spotFor;
  Offset _spotAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    widget.caption.addListener(_lineChanged);
    widget.paused?.addListener(_pauseChanged);
  }

  @override
  void didUpdateWidget(CaptionOverlay old) {
    super.didUpdateWidget(old);
    if (!identical(old.caption, widget.caption)) {
      old.caption.removeListener(_lineChanged);
      widget.caption.addListener(_lineChanged);
    }
    if (!identical(old.paused, widget.paused)) {
      old.paused?.removeListener(_pauseChanged);
      widget.paused?.addListener(_pauseChanged);
      _pauseChanged();
    }
  }

  @override
  void dispose() {
    _turn?.cancel();
    widget.caption.removeListener(_lineChanged);
    widget.paused?.removeListener(_pauseChanged);
    super.dispose();
  }

  bool get _held => widget.paused?.value ?? false;

  /// The show was held or goes on: the page's time holds with it.
  void _pauseChanged() => _held ? _turn?.pause() : _turn?.resume();

  void _lineChanged() {
    if (!mounted) return;
    setState(() {
      // A new line starts on its first page.
      _turn?.cancel();
      _turn = null;
      _pagesFor = null;
      _pagesOf = null;
      _spot = null;
    });
  }

  /// Turns the pages of the line on screen, each after its share of the line's length.
  void _schedule(Caption caption) {
    _turn?.cancel();
    _turn = null;
    final length = caption.length;
    if (length == null || _page >= _pages.length - 1) return;
    final times = pageTimes(_pages, length * CaptionOverlay.pageLead);
    _turn = PausableTimer(times[_page], () {
      if (!mounted || !identical(widget.caption.value, caption)) return;
      setState(() => _page = math.min(_page + 1, _pages.length - 1));
      _schedule(caption);
    }, paused: _held);
  }

  @override
  Widget build(BuildContext context) {
    final caption = widget.caption.value;
    if (caption == null) {
      widget.layout?.value = null;
      return const SizedBox.shrink();
    }
    final facts = widget.facts;
    return LayoutBuilder(
      builder: (context, box) => facts == null
          ? _lay(context, box.biggest, caption, CaptionFacts.none)
          : ValueListenableBuilder<CaptionFacts>(
              valueListenable: facts,
              builder: (context, facts, _) {
                if (!identical(facts.line, caption)) {
                  widget.layout?.value = null;
                  return const SizedBox.shrink();
                }
                return _lay(context, box.biggest, caption, facts);
              },
            ),
    );
  }

  Widget _lay(
      BuildContext context, Size size, Caption caption, CaptionFacts facts) {
    final stage = widget.stageBox;
    final dress = widget.dress;
    final unit = stage.height * StageGeometry.captionFontFraction;
    if (unit <= 0) return const SizedBox.shrink();
    final scale = stage.height / StageGeometry.height;
    Rect onScreen(Rect r) => Rect.fromLTRB(
        stage.left + r.left * scale,
        stage.top + r.top * scale,
        stage.left + r.right * scale,
        stage.top + r.bottom * scale);
    final tone = facts.tone;
    final background = widget.background
        .shown(highContrast: MediaQuery.highContrastOf(context));
    final textOnly = background == CaptionBackground.textOnly;
    final inks = dress.captionInks(context, tone);
    final style = dress.captionText(context,
        tone: tone,
        fontSize: unit,
        fontFamily: widget.fontFamily,
        outlined: textOnly);
    // The caption scales with the stage; a large system text size still counts, capped so the
    // lines stay few.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final direction = Directionality.of(context);
    final speaker = facts.speaker;
    final bubble = widget.style == CaptionStyle.bubble &&
        caption.role != null &&
        speaker != null;
    final name = bubble ? null : caption.speakerName;
    final maxText = bubble
        ? (CaptionOverlay.bubbleUnits - 1.4) * unit
        : CaptionOverlay.subtitleUnits * unit;
    final maxLines =
        bubble ? CaptionOverlay.bubbleLines : CaptionOverlay.subtitleLines;

    InlineSpan span(String page) => TextSpan(style: style, children: [
          if (name != null && _nameShown) ...[
            TextSpan(
                text: name,
                style: TextStyle(
                    decoration: TextDecoration.underline,
                    decorationColor: inks.line,
                    decorationThickness: 1.6)),
            const TextSpan(text: ': '),
          ],
          TextSpan(text: page),
        ]);
    TextPainter painted(String page, double width) => TextPainter(
          text: span(page),
          maxLines: maxLines,
          textAlign: TextAlign.center,
          textDirection: direction,
          textScaler: scaler,
        )..layout(maxWidth: width);

    // The pages: made once per line and measure, kept while both stay.
    final key = (bubble, style, scaler, maxText, direction, name);
    if (!identical(_pagesOf, caption) || _pagesFor != key) {
      final sameLine = identical(_pagesOf, caption);
      _pagesOf = caption;
      _pagesFor = key;
      _nameShown = true;
      if (name != null) {
        final p = painted('M', maxText);
        _nameShown = !p.didExceedMaxLines;
        p.dispose();
      }
      _pages = captionPages(caption.text, (page) {
        final p = painted(page, maxText);
        final fits = !p.didExceedMaxLines;
        p.dispose();
        return fits;
      });
      _measured.clear();
      // The same line measured anew (the screen turned): it stays near where it was.
      _page = sameLine ? math.min(_page, _pages.length - 1) : 0;
      _schedule(caption);
    }
    final page = math.min(_page, _pages.length - 1);
    final text = _pages[page];
    final measured = _measured[page] ??= () {
      // The lines balanced: the least width that keeps the page's lines.
      final full = painted(text, maxText);
      final lines = math.max(1, full.computeLineMetrics().length);
      var best = (full.width, full.height);
      full.dispose();
      var low = 0.0, high = maxText;
      for (var i = 0; i < 9; i++) {
        final mid = (low + high) / 2;
        final p = painted(text, mid);
        final keeps =
            !p.didExceedMaxLines && p.computeLineMetrics().length <= lines;
        if (keeps) {
          high = mid;
          best = (p.width, p.height);
        } else {
          low = mid;
        }
        p.dispose();
      }
      return (
        width: math.min(maxText, best.$1.ceilToDouble() + 1),
        height: best.$2,
        lines: lines
      );
    }();

    final words = SizedBox(
      width: measured.width,
      child: RichText(
        key: const ValueKey('captionText'),
        text: span(text),
        maxLines: maxLines,
        textAlign: TextAlign.center,
        textScaler: scaler,
      ),
    );
    final fill = dress.captionFill(context, tone, background);

    if (bubble) {
      final padding =
          EdgeInsets.symmetric(horizontal: unit * 0.7, vertical: unit * 0.35);
      final width = measured.width + padding.horizontal;
      final height = measured.height + padding.vertical;
      CaptionBox boxOf(Rect r) => CaptionBox(r.left, r.top, r.right, r.bottom);
      final speakerBox = boxOf(onScreen(speaker));
      final stageBox = boxOf(stage);
      final spotFor = (caption, page);
      final at = Offset(speakerBox.centerX, speakerBox.centerY);
      if (_spot == null ||
          _spotFor != spotFor ||
          !bubbleKeepsSpot(
              thenX: _spotAt.dx,
              thenY: _spotAt.dy,
              nowX: at.dx,
              nowY: at.dy,
              width: width)) {
        _spot = bubblePlace(
          width: width,
          height: height,
          speaker: speakerBox,
          figures: [for (final f in facts.figures) boxOf(onScreen(f))],
          stage: stageBox,
          unit: unit,
        ).spot;
        _spotFor = spotFor;
        _spotAt = at;
      }
      final placed = bubbleAt(_spot!,
              width: width,
              height: height,
              speaker: speakerBox,
              stage: stageBox,
              unit: unit)
          .box;
      final mouth = facts.mouth == null
          ? null
          : onScreen(facts.mouth! & Size.zero).topLeft;
      final tip = tailTip(
        bubble: placed,
        speaker: speakerBox,
        targetX: mouth?.dx ?? speakerBox.centerX,
        targetY: mouth?.dy ?? speakerBox.top + speakerBox.height * 0.2,
        unit: unit,
      );
      final rect =
          Rect.fromLTWH(placed.left, placed.top, placed.width, placed.height);
      final tipAt = tip == null ? null : Offset(tip.x, tip.y);
      widget.layout?.value = CaptionLayout(
          plate: rect,
          lines: measured.lines,
          page: page,
          pages: _pages.length,
          tone: tone,
          fill: fill,
          spot: _spot,
          tailTip: tipAt);
      return Stack(clipBehavior: Clip.none, children: [
        Positioned.fromRect(
          rect: rect,
          child: KeyedSubtree(
            key: const ValueKey('speechBubble'),
            child: dress.speechBubble(context,
                tone: tone,
                fill: fill,
                tailTip: tipAt == null ? null : tipAt - rect.topLeft,
                padding: padding,
                child:
                    KeyedSubtree(key: const ValueKey('caption'), child: words)),
          ),
        ),
      ]);
    }

    final padding =
        EdgeInsets.symmetric(horizontal: unit * 0.8, vertical: unit * 0.3);
    final width = measured.width + padding.horizontal;
    final height = measured.height + padding.vertical;
    final pictureBottom = onScreen(facts.opening).bottom;
    final top = subtitleTop(
        pictureBottom: pictureBottom,
        safeBottom: size.height - widget.safe.bottom,
        plateHeight: height,
        unit: unit,
        top: widget.safe.top);
    final left = (stage.center.dx - width / 2)
        .clamp(0.0, math.max(0.0, size.width - width))
        .toDouble();
    final rect = Rect.fromLTWH(left, top, width, height);
    widget.layout?.value = CaptionLayout(
        plate: rect,
        lines: measured.lines,
        page: page,
        pages: _pages.length,
        tone: tone,
        fill: fill);
    // What lies on the black frame hides nothing: it is drawn solid; a plate across the
    // picture's edge is drawn in two parts.
    final solid = dress.captionFill(context, tone, CaptionBackground.solid);
    final edge = (pictureBottom - top).clamp(0.0, height).toDouble();
    Widget plate(double fill) => dress.subtitlePlate(context,
        tone: tone,
        fill: fill,
        padding: EdgeInsets.zero,
        child: const SizedBox.expand());
    return Stack(children: [
      Positioned.fromRect(
        rect: rect,
        child: Stack(
          key: const ValueKey('caption'),
          fit: StackFit.expand,
          children: [
            if (!textOnly) ...[
              if (edge > 0)
                ClipRect(
                  clipper: _Rows(0, edge),
                  child: plate(fill),
                ),
              if (edge < height)
                ClipRect(
                  key: const ValueKey('captionOnBlack'),
                  clipper: _Rows(edge, height),
                  child: plate(solid),
                ),
            ],
            Padding(padding: padding, child: words),
          ],
        ),
      ),
    ]);
  }
}

/// Clips to the rows from [from] to [to] of a box, its full width (and a little more: a
/// drawn plate's edge may reach past its box).
class _Rows extends CustomClipper<Rect> {
  const _Rows(this.from, this.to);

  final double from, to;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-8, from == 0 ? -8 : from,
      size.width + 8, to >= size.height ? to + 8 : to);

  @override
  bool shouldReclip(_Rows old) => old.from != from || old.to != to;
}
