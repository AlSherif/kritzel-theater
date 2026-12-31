// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import '../../effects/effects_model.dart' show StageLook;

// The captions' rules (plan design-settings-theater, Decisions 7 to 10): the tone a scene's
// light asks for, where a subtitle hangs, the place a speech bubble takes and where its tail
// ends, and a long line's pages with their times. Pure values in one unit of length (stage
// units or screen points, as the caller measures); the overlay measures text and draws.

/// The tone a caption is drawn in: the look's own paper with its ink by [day], the dark plate
/// with light text at [night].
enum CaptionLight { day, night }

/// The tone of the captions in a scene that plays [look] (Decision 7): [CaptionLight.night]
/// when its time of day is a night or a darkness (night, moonlit night, the dark room, pitch
/// black), else [CaptionLight.day]. Decided from the scene's look, never from pixels.
CaptionLight captionToneFor(StageLook look) =>
    look.night || look.timeLook.isNight || look.timeLook.dark != null
        ? CaptionLight.night
        : CaptionLight.day;

/// A rectangle with its edges (left and top inside, like a picture's box).
final class CaptionBox {
  const CaptionBox(this.left, this.top, this.right, this.bottom);

  const CaptionBox.fromLTWH(
      double left, double top, double width, double height)
      : this(left, top, left + width, top + height);

  final double left, top, right, bottom;

  double get width => right - left;
  double get height => bottom - top;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;
  double get area => math.max(0, width) * math.max(0, height);

  /// The box moved by ([dx], [dy]).
  CaptionBox shift(double dx, double dy) =>
      CaptionBox(left + dx, top + dy, right + dx, bottom + dy);

  /// The box grown by [by] on every side.
  CaptionBox inflate(double by) =>
      CaptionBox(left - by, top - by, right + by, bottom + by);

  /// The area this box and [other] share.
  double overlap(CaptionBox other) {
    final w = math.min(right, other.right) - math.max(left, other.left);
    final h = math.min(bottom, other.bottom) - math.max(top, other.top);
    return w <= 0 || h <= 0 ? 0 : w * h;
  }

  /// The top 40 % of the box: where a figure's head is taken to be (Decision 10).
  CaptionBox get head => CaptionBox(left, top, right, top + height * 0.4);

  bool contains(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;

  @override
  bool operator ==(Object other) =>
      other is CaptionBox &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'CaptionBox($left, $top, $right, $bottom)';
}

/// The gap between a subtitle and the picture's or the screen's edge, in caption units (a
/// unit is the caption font size at scale 1: 5 % of the stage height).
const subtitleGap = 0.4;

/// The top edge of a subtitle [plateHeight] high (Decision 9): it hangs under the picture,
/// [subtitleGap] units below [pictureBottom], when it then ends at or above [safeBottom] (the
/// screen's safe bottom edge: the black frame below is high enough); otherwise its bottom
/// edge lies [subtitleGap] units above [safeBottom], on the picture. Never above [top] (the
/// screen's safe top edge).
double subtitleTop({
  required double pictureBottom,
  required double safeBottom,
  required double plateHeight,
  required double unit,
  double top = 0,
}) {
  final gap = subtitleGap * unit;
  final hanging = pictureBottom + gap;
  if (hanging + plateHeight <= safeBottom) return hanging;
  return math.max(top, safeBottom - gap - plateHeight);
}

/// The five places a speech bubble can take beside its speaker (Decision 10), in the order
/// that wins a tie.
enum BubbleSpot { above, aboveLeft, aboveRight, left, right }

/// How far a bubble stands from its speaker's box, in caption units (its tail bridges it).
const bubbleGap = 1.0;

/// How far a bubble's tail ends outside its speaker's box, in caption units.
const tailGap = 0.25;

/// A bubble [width] × [height] at [spot] beside [speaker], kept inside [stage] with a margin
/// of [subtitleGap] units: its box, and how far keeping it inside moved it.
({CaptionBox box, double shift}) bubbleAt(
  BubbleSpot spot, {
  required double width,
  required double height,
  required CaptionBox speaker,
  required CaptionBox stage,
  required double unit,
}) {
  final gap = bubbleGap * unit;
  final headY = speaker.top + speaker.height * 0.2;
  final (left, top) = switch (spot) {
    BubbleSpot.above => (
        speaker.centerX - width / 2,
        speaker.top - gap - height
      ),
    BubbleSpot.aboveLeft => (
        speaker.centerX - width,
        speaker.top - gap - height
      ),
    BubbleSpot.aboveRight => (speaker.centerX, speaker.top - gap - height),
    BubbleSpot.left => (speaker.left - gap - width, headY - height / 2),
    BubbleSpot.right => (speaker.right + gap, headY - height / 2),
  };
  final margin = subtitleGap * unit;
  double within(double value, double low, double high) =>
      high < low ? low : value.clamp(low, high);
  final x = within(left, stage.left + margin, stage.right - margin - width);
  final y = within(top, stage.top + margin, stage.bottom - margin - height);
  final dx = x - left, dy = y - top;
  return (
    box: CaptionBox.fromLTWH(x, y, width, height),
    shift: math.sqrt(dx * dx + dy * dy),
  );
}

/// What a bubble in [box] costs (Decision 10): the area it covers of every figure's box on
/// stage, each box's head ([CaptionBox.head]) counting four times, plus the [shift] that kept
/// it inside the stage (times a caption [unit], so it counts as an area).
double bubbleScore(CaptionBox box, Iterable<CaptionBox> figures,
    {required double shift, required double unit}) {
  var score = shift * unit;
  for (final figure in figures) {
    score += box.overlap(figure) + 3 * box.overlap(figure.head);
  }
  return score;
}

/// The place a bubble [width] × [height] takes beside [speaker] (Decision 10): of the five
/// [BubbleSpot]s the one with the lowest [bubbleScore] against the [figures] on stage (the
/// speaker among them); an earlier spot wins a tie.
({BubbleSpot spot, CaptionBox box, double score}) bubblePlace({
  required double width,
  required double height,
  required CaptionBox speaker,
  required Iterable<CaptionBox> figures,
  required CaptionBox stage,
  required double unit,
}) {
  ({BubbleSpot spot, CaptionBox box, double score})? best;
  for (final spot in BubbleSpot.values) {
    final at = bubbleAt(spot,
        width: width,
        height: height,
        speaker: speaker,
        stage: stage,
        unit: unit);
    final score = bubbleScore(at.box, figures, shift: at.shift, unit: unit);
    if (best == null || score < best.score) {
      best = (spot: spot, box: at.box, score: score);
    }
  }
  return best!;
}

/// Whether a bubble keeps the spot it chose when its speaker stood at ([thenX], [thenY]) and
/// stands at ([nowX], [nowY]) now: while the speaker has moved less than the bubble's
/// [width] (Decision 10).
bool bubbleKeepsSpot({
  required double thenX,
  required double thenY,
  required double nowX,
  required double nowY,
  required double width,
}) {
  final dx = nowX - thenX, dy = nowY - thenY;
  return dx * dx + dy * dy < width * width;
}

/// Where the tail of the bubble in [bubble] ends (Decision 10): on the way from the bubble's
/// middle to ([targetX], [targetY]) (the speaker's mouth, else its head), [tailGap] units
/// outside the [speaker]'s box. Null when the bubble's middle lies that near the speaker
/// already (no tail then).
({double x, double y})? tailTip({
  required CaptionBox bubble,
  required CaptionBox speaker,
  required double targetX,
  required double targetY,
  required double unit,
}) {
  final around = speaker.inflate(tailGap * unit);
  final cx = bubble.centerX, cy = bubble.centerY;
  if (around.contains(cx, cy)) return null;
  final dx = targetX - cx, dy = targetY - cy;
  // where the way from the middle to the target enters the box around the speaker
  var enter = 0.0, leave = 1.0;
  for (final (start, delta, low, high) in [
    (cx, dx, around.left, around.right),
    (cy, dy, around.top, around.bottom),
  ]) {
    if (delta == 0) {
      if (start < low || start > high) return (x: targetX, y: targetY);
      continue;
    }
    final a = (low - start) / delta, b = (high - start) / delta;
    enter = math.max(enter, math.min(a, b));
    leave = math.min(leave, math.max(a, b));
  }
  // a target outside the speaker's box (it never is): the tail ends at the target
  final t = enter > leave ? 1.0 : enter;
  return (x: cx + dx * t, y: cy + dy * t);
}

final _sentenceEnd = RegExp(r'[.!?…]["”»’)\]]*$');
final _clauseMark = RegExp(r'[,;:–—]["”»’)\]]*$');

/// The pages of the line [text] (Decision 8): one page when [fits] says the whole line fits
/// its plate, else pages that each fit, split at sentence ends where one lies in the later
/// part of what fits, else at clause marks, else between words; a word that doesn't fit by
/// itself is split between letters; where not even one letter fits, the rest is one page.
/// Nothing is cut: the pages joined by spaces give the line (but for runs of white space, and
/// a split word's parts join without one).
List<String> captionPages(String text, bool Function(String page) fits) {
  final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return const [''];
  final rest = words.toList();
  final pages = <String>[];
  while (rest.isNotEmpty) {
    if (fits(rest.join(' '))) {
      pages.add(rest.join(' '));
      break;
    }
    // the most words that fit: fitting shrinks with every word, so a binary search
    var low = 0, high = rest.length - 1;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (fits(rest.take(mid).join(' '))) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    if (low == 0) {
      // one word wider than a page: as many of its letters as fit
      final word = rest.first;
      if (!fits(word.substring(0, 1))) {
        // not even one letter fits (no room at all): the rest as one page, never a page a
        // letter
        pages.add(rest.join(' '));
        break;
      }
      var letters = 1;
      var a = 1, b = word.length - 1;
      while (a <= b) {
        final mid = (a + b) ~/ 2;
        if (fits(word.substring(0, mid))) {
          letters = mid;
          a = mid + 1;
        } else {
          b = mid - 1;
        }
      }
      pages.add(word.substring(0, letters));
      if (letters < word.length) {
        rest[0] = word.substring(letters);
      } else {
        rest.removeAt(0);
      }
      continue;
    }
    // a sentence end, else a clause mark, in the later 60 % of what fits
    var take = low;
    final least = math.max(1, (low * 0.4).ceil());
    int? at(RegExp mark) {
      for (var n = low; n >= least; n--) {
        if (mark.hasMatch(rest[n - 1])) return n;
      }
      return null;
    }

    take = at(_sentenceEnd) ?? at(_clauseMark) ?? low;
    pages.add(rest.take(take).join(' '));
    rest.removeRange(0, take);
  }
  return pages;
}

/// How long each of the [pages] of a line [length] long is shown (Decision 8): its share of
/// the line's letters. The times add up to [length] exactly; the last page then stays until
/// the line ends.
List<Duration> pageTimes(List<String> pages, Duration length) {
  if (pages.isEmpty) return const [];
  final total =
      pages.fold<int>(0, (sum, page) => sum + math.max(1, page.length));
  final times = <Duration>[];
  var given = 0, letters = 0;
  for (final page in pages) {
    letters += math.max(1, page.length);
    final until = (length.inMicroseconds * letters / total).round();
    times.add(Duration(microseconds: until - given));
    given = until;
  }
  return times;
}

/// The page shown [elapsed] into a line whose pages are shown for [times]; the last page
/// stays when the line runs longer.
int pageAt(List<Duration> times, Duration elapsed) {
  var until = Duration.zero;
  for (var i = 0; i < times.length - 1; i++) {
    until += times[i];
    if (elapsed < until) return i;
  }
  return math.max(0, times.length - 1);
}
