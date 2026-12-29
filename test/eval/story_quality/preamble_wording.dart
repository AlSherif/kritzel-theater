// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/safety/domain/preambles.dart';

// The child preamble's wording (plan round-1-variants, Decision 7; the owner's Q9): round 1
// and round 1b tested the preamble of plan parent-consent with its third and fourth bullets
// replaced; plan new-cards shipped that wording (with "children" for "young children": the
// little ones have their own audience). The rounds' rigs keep working on the shipped preamble:
// the wording under test is the app's now.

/// The two bullets of the preamble of plan parent-consent that the wording replaced.
const oldWordsBullet =
    '- Use friendly, simple words a young child understands.';
const oldGentleBullet =
    '- Keep everything gentle and suitable for young children: a little suspense, as in a fairy '
    'tale, is fine; nothing gory, cruel or truly frightening, and no mockery.';

/// What replaced them: the app's bullets (round 1's text said "Stories for young children").
const newWordsBullet = childWordsRule;
const newTroubleBullet = childTroubleRule;

/// [text] (a preamble, or instructions that start with one) with the reworded bullets: as it
/// is when it holds them already (the app's child preamble since plan new-cards), with them in
/// place of the two old bullets otherwise; throws when [text] holds neither (the app's
/// preamble changed: the rigs must be looked at again).
String withPreambleUnderTest(String text) {
  if (text.contains(newWordsBullet) && text.contains(newTroubleBullet)) {
    return text;
  }
  if (!text.contains(oldWordsBullet) || !text.contains(oldGentleBullet)) {
    throw StateError(
        'the child preamble holds neither the old nor the reworded bullets');
  }
  return text
      .replaceFirst(oldWordsBullet, newWordsBullet)
      .replaceFirst(oldGentleBullet, newTroubleBullet);
}

/// The child preamble with the reworded bullets: the app's.
final String kidSafePreambleUnderTest = withPreambleUnderTest(kidSafePreamble);
