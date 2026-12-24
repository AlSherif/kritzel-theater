// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory;

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';

/// Labels of the AI scan's values (plan ai-results-review): tag categories, size classes and the
/// fixed tag words. The words are stored in English (owner, 2026-12-16): a fixed-list id is shown
/// in the app's language, an open word (kind, theme, setting) or a word outside a list as
/// stored.

/// The localized name of a tag category.
String tagCategoryLabel(AppLocalizations l10n, TagCategory category) =>
    switch (category) {
      TagCategory.kind => l10n.tagCategoryKind,
      TagCategory.form => l10n.tagCategoryForm,
      TagCategory.style => l10n.tagCategoryStyle,
      TagCategory.mood => l10n.tagCategoryMood,
      TagCategory.character => l10n.tagCategoryCharacter,
      TagCategory.pose => l10n.tagCategoryPose,
      TagCategory.theme => l10n.tagCategoryTheme,
      TagCategory.setting => l10n.tagCategorySetting,
      TagCategory.technique => l10n.tagCategoryTechnique,
      TagCategory.lightsource => l10n.tagCategoryLightsource,
      TagCategory.glow => l10n.tagCategoryGlow,
    };

/// The localized size class.
String sizeClassLabel(AppLocalizations l10n, SizeClass size) => switch (size) {
      SizeClass.tiny => l10n.sizeTiny,
      SizeClass.small => l10n.sizeSmall,
      SizeClass.medium => l10n.sizeMedium,
      SizeClass.large => l10n.sizeLarge,
      SizeClass.huge => l10n.sizeHuge,
    };

/// How a tag [word] of [category] is shown: a word of the category's fixed list in the app's
/// language, any other word as stored.
String tagWordLabel(AppLocalizations l10n, TagCategory category, String word) {
  final id = category.fixedWordOf(word);
  final label = id == null ? null : fixedTagWordLabels[id];
  return label == null ? word : label(l10n);
}

/// The label of every fixed tag word id (`TagCategory.fixedWords`), one ARB string each.
final fixedTagWordLabels = <String, String Function(AppLocalizations)>{
  'round': (l) => l.tagWordRound,
  'oval': (l) => l.tagWordOval,
  'long': (l) => l.tagWordLong,
  'thin': (l) => l.tagWordThin,
  'wide': (l) => l.tagWordWide,
  'angular': (l) => l.tagWordAngular,
  'rectangular': (l) => l.tagWordRectangular,
  'square': (l) => l.tagWordSquare,
  'triangular': (l) => l.tagWordTriangular,
  'pointed': (l) => l.tagWordPointed,
  'jagged': (l) => l.tagWordJagged,
  'curved': (l) => l.tagWordCurved,
  'wavy': (l) => l.tagWordWavy,
  'heart_shaped': (l) => l.tagWordHeartShaped,
  'star_shaped': (l) => l.tagWordStarShaped,
  'rayed': (l) => l.tagWordRayed,
  'irregular': (l) => l.tagWordIrregular,
  'simple': (l) => l.tagWordSimple,
  'cute': (l) => l.tagWordCute,
  'comic': (l) => l.tagWordComic,
  'manga': (l) => l.tagWordManga,
  'colourful': (l) => l.tagWordColourful,
  'scribbly': (l) => l.tagWordScribbly,
  'sketchy': (l) => l.tagWordSketchy,
  'line_drawing': (l) => l.tagWordLineDrawing,
  'stick_figures': (l) => l.tagWordStickFigures,
  'painterly': (l) => l.tagWordPainterly,
  'detailed': (l) => l.tagWordDetailed,
  'bold': (l) => l.tagWordBold,
  'delicate': (l) => l.tagWordDelicate,
  'playful': (l) => l.tagWordPlayful,
  'cheerful': (l) => l.tagWordCheerful,
  'calm': (l) => l.tagWordCalm,
  'loving': (l) => l.tagWordLoving,
  'friendly': (l) => l.tagWordFriendly,
  'cosy': (l) => l.tagWordCosy,
  'bright': (l) => l.tagWordBright,
  'surprised': (l) => l.tagWordSurprised,
  'curious': (l) => l.tagWordCurious,
  'gentle': (l) => l.tagWordGentle,
  'dreamy': (l) => l.tagWordDreamy,
  'sleepy': (l) => l.tagWordSleepy,
  'excited': (l) => l.tagWordExcited,
  'proud': (l) => l.tagWordProud,
  'mysterious': (l) => l.tagWordMysterious,
  'magical': (l) => l.tagWordMagical,
  'funny': (l) => l.tagWordFunny,
  'sad': (l) => l.tagWordSad,
  'angry': (l) => l.tagWordAngry,
  'scared': (l) => l.tagWordScared,
  'neutral': (l) => l.tagWordNeutral,
  'kind': (l) => l.tagWordKind,
  'lively': (l) => l.tagWordLively,
  'shy': (l) => l.tagWordShy,
  'brave': (l) => l.tagWordBrave,
  'wise': (l) => l.tagWordWise,
  'cuddly': (l) => l.tagWordCuddly,
  'cheeky': (l) => l.tagWordCheeky,
  'protective': (l) => l.tagWordProtective,
  'strong': (l) => l.tagWordStrong,
  'loyal': (l) => l.tagWordLoyal,
  'sociable': (l) => l.tagWordSociable,
  'elegant': (l) => l.tagWordElegant,
  'grumpy': (l) => l.tagWordGrumpy,
  'standing': (l) => l.tagWordStanding,
  'sitting': (l) => l.tagWordSitting,
  'lying': (l) => l.tagWordLying,
  'sleeping': (l) => l.tagWordSleeping,
  'walking': (l) => l.tagWordWalking,
  'running': (l) => l.tagWordRunning,
  'jumping': (l) => l.tagWordJumping,
  'flying': (l) => l.tagWordFlying,
  'floating': (l) => l.tagWordFloating,
  'swimming': (l) => l.tagWordSwimming,
  'hanging': (l) => l.tagWordHanging,
  'crouching': (l) => l.tagWordCrouching,
  'hiding': (l) => l.tagWordHiding,
  'dancing': (l) => l.tagWordDancing,
  'waving': (l) => l.tagWordWaving,
  'arms_out': (l) => l.tagWordArmsOut,
  'wings_spread': (l) => l.tagWordWingsSpread,
  'held': (l) => l.tagWordHeld,
  'growing': (l) => l.tagWordGrowing,
  'pencil': (l) => l.tagWordPencil,
  'coloured_pencil': (l) => l.tagWordColouredPencil,
  'felt_pen': (l) => l.tagWordFeltPen,
  'crayon': (l) => l.tagWordCrayon,
  'watercolour': (l) => l.tagWordWatercolour,
  'paint': (l) => l.tagWordPaint,
  'finger_paint': (l) => l.tagWordFingerPaint,
  'ink': (l) => l.tagWordInk,
  'ballpoint_pen': (l) => l.tagWordBallpointPen,
  'chalk': (l) => l.tagWordChalk,
  'sun': (l) => l.tagWordSun,
  'moon': (l) => l.tagWordMoon,
  'star': (l) => l.tagWordStar,
  'lamp': (l) => l.tagWordLamp,
  'candle': (l) => l.tagWordCandle,
  'fire': (l) => l.tagWordFire,
  'window': (l) => l.tagWordWindow,
  'rainbow': (l) => l.tagWordRainbow,
  'magic': (l) => l.tagWordMagic,
  'other_light': (l) => l.tagWordOtherLight,
  'optional': (l) => l.tagWordOptional,
  'warm': (l) => l.tagWordWarm,
  'golden': (l) => l.tagWordGolden,
  'white': (l) => l.tagWordWhite,
  'silver': (l) => l.tagWordSilver,
  'blue': (l) => l.tagWordBlue,
  'green': (l) => l.tagWordGreen,
  'pink': (l) => l.tagWordPink,
  'purple': (l) => l.tagWordPurple,
  'red': (l) => l.tagWordRed,
  'changing': (l) => l.tagWordChanging,
  'yellow': (l) => l.tagWordYellow,
  'orange': (l) => l.tagWordOrange,
  'cold': (l) => l.tagWordCold,
};
