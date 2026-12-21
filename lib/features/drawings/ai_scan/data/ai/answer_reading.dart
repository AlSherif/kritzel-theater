// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show TagSet;

import '../../../library/library.dart';

/// Helpers shared by the scan's and the parts request's parsers, on top of `ai_access`'s
/// [AnswerReader] (architecture review A5). They never cut or drop what an answer says (owner,
/// 2026-12-15: "We never want to drop or cut anything"): a value they can't map, and every field
/// the format doesn't have, is kept as written in the finding's extras.

/// The word a choice field answers when it can't tell (the schemas have no null: not every
/// provider accepts null in an `enum` or a union type). Read as "not known", not kept.
const unknownChoice = PortableSchema.unknown;

/// How a model writes its boxes and points. The scan asks for [unit]; a model that answers
/// consistently in another convention gets an entry in [modelBoxConventions] (with the
/// evaluation's evidence, plan ai-scan-contract Decision 5).
enum BoxConvention {
  /// `[x0, y0, x1, y1]` and `[x, y]` in 0..1, as asked. A value above [thousandthsAbove] is
  /// read in 0..1000 instead: Gemini 3.1 Flash Lite answered most boxes in 0..1000 and mixed
  /// both within one box, even within one axis (`[0.026, 145, 0.194, 0.62]`; evaluation
  /// 2026-12-15); a model answering in 0..1 never writes such a value. A 1 meant as a
  /// thousandth is read as 1 (the far edge): the one value this can't tell apart.
  unit,

  /// `[x0, y0, x1, y1]` and `[x, y]` in 0..1000.
  thousand,

  /// `[y0, x0, y1, x1]` and `[y, x]` in 0..1000.
  thousandYFirst,
}

/// The models known to answer in another box convention, by model id prefix. Empty until the
/// evaluation shows one (docs/evaluations/ai-scan.md).
const modelBoxConventions = <String, BoxConvention>{};

/// The convention of [model]: the entry whose key starts its id, else [BoxConvention.unit].
BoxConvention boxConventionOf(String model) {
  for (final MapEntry(:key, :value) in modelBoxConventions.entries) {
    if (model.startsWith(key)) return value;
  }
  return BoxConvention.unit;
}

/// Above this, a coordinate in the [BoxConvention.unit] convention is in thousandths.
const thousandthsAbove = 1.5;

/// [v] (`[x0, y0, x1, y1]` or `[x, y]` as written) in 0..1 coordinates, x first.
List<double> _converted(List<double> v, BoxConvention convention) =>
    switch (convention) {
      BoxConvention.unit => _unitOrThousandths(v),
      BoxConvention.thousand => [for (final n in v) n / 1000],
      BoxConvention.thousandYFirst => [
          for (var i = 0; i < v.length; i += 2) ...[
            v[i + 1] / 1000,
            v[i] / 1000
          ],
        ],
    };

/// [v] with each value above [thousandthsAbove] divided by 1000.
List<double> _unitOrThousandths(List<double> v) => [
      for (final n in v) n > thousandthsAbove ? n / 1000 : n,
    ];

/// Reads the fields of one answer object ([source]) and collects what it can't map, and every
/// field nobody read, in [extras]; boxes and points under [convention], tags as a [TagSet].
final class FieldReader extends AnswerReader {
  FieldReader(super.source, this.convention,
      {this.minBoxSide = AnalysisLimits.minBoxSide});

  final BoxConvention convention;

  /// The smallest side a box may have ([NormRect.sanitized]); smaller where the answer's
  /// fractions are of a larger picture than the figure the box belongs to (plan mouths).
  final double minBoxSide;

  /// The box [key] means under [convention] ([NormRect.sanitized]); the value as written is kept
  /// when the box had to be clamped or swapped, or is unusable (then null).
  NormRect? box(String key) {
    final v = numbers(key, 4);
    if (v == null) return null;
    final c = _converted(v, convention);
    final box = NormRect.sanitized(c[0], c[1], c[2], c[3], minSide: minBoxSide);
    if (box == null || !_same(box.toList(), c)) keep(key);
    return box;
  }

  /// The point [key] means under [convention], clamped to 0..1; null for an empty list ("not
  /// known"); the value as written is kept when it was clamped or isn't two numbers.
  NormPoint? point(String key) {
    final value = source[key];
    if (value is List && value.isEmpty) {
      markRead(key);
      return null;
    }
    final v = numbers(key, 2);
    if (v == null) return null;
    final c = _converted(v, convention);
    final point = NormPoint.sanitized(c[0], c[1]);
    if (point == null || !_same(point.toList(), c)) keep(key);
    return point;
  }

  /// The tags of [key] (an object of category id → list of words, [AnswerReader.wordLists]) as
  /// a [TagSet] ([TagSet.fromAnswer]).
  TagSet tags(String key) => TagSet.fromAnswer(wordLists(key));
}

bool _same(List<double> a, List<double> b) {
  for (var i = 0; i < a.length; i++) {
    if ((a[i] - b[i]).abs() > 1e-9) return false;
  }
  return true;
}
