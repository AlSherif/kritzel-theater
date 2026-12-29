// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../ai_scan/ai_scan.dart';
import '../../library/library.dart';
import '../domain/picture_fields.dart';

/// How each picture is named where a picture is a choice or a mark: its title, else "Picture
/// from Dec 14" (pictures of one day numbered), by its id.
Map<String, String> pictureLabelsOf(BuildContext context,
    List<Drawing> drawings, Map<DrawingId, String> titles) {
  final l10n = AppLocalizations.of(context);
  return {
    for (final MapEntry(:key, :value)
        in drawingDateLabels(context, drawings).entries)
      key.value: titles[key] ?? l10n.libraryDrawingFrom(value),
  };
}

/// A tag as the library spells it ([tags]: the spelling that sorts first), by its key.
String tagSpelling(List<TagCount> tags, String key) {
  for (final t in tags) {
    if (tagKey(t.tag) == key) return t.tag;
  }
  return key;
}

String _yesNo(AppLocalizations l10n, String id, String yes, String no) =>
    id == FigureFind.yes ? yes : no;

/// The labels of the Figures tab's fields ([figureFields]). [pictures], [tags] and [stories]
/// name the open choices: a picture by its label, a tag by its spelling, a story by its title.
FindLabels figureFindLabels(AppLocalizations l10n,
    {Map<String, String> pictures = const {},
    List<TagCount> tags = const [],
    Map<String, String> stories = const {}}) {
  final categories = {
    for (final c in TagCategory.values) FigureFind.category(c): c,
  };
  return FindLabels(
    target: (id) => switch (id) {
      FigureFind.name => l10n.findName,
      FigureFind.what => l10n.findWhat,
      FigureFind.summary => l10n.findSummary,
      FigureFind.tags => l10n.findTags,
      _ => id,
    },
    group: (id) => switch (id) {
      FigureFind.kind => l10n.findKind,
      FigureFind.role => l10n.findRole,
      FigureFind.speaks => l10n.findSpeaks,
      FigureFind.tags => l10n.findTags,
      FigureFind.colour => l10n.findColour,
      FigureFind.size => l10n.findSize,
      FigureFind.parts => l10n.findParts,
      FigureFind.named => l10n.findNamed,
      FigureFind.used => l10n.findUsed,
      FigureFind.picture => l10n.findPicture,
      _ => switch (categories[id]) {
          final category? => tagCategoryLabel(l10n, category),
          null => id,
        },
    },
    choice: (group, id) => switch (group) {
      FigureFind.kind => id == FigureFind.background
          ? l10n.findKindBackground
          : l10n.findKindFigure,
      FigureFind.role => switch (
            DefaultRole.values.where((r) => r.name == id).firstOrNull) {
          final role? => roleLabel(l10n, role),
          null => id,
        },
      FigureFind.speaks =>
        _yesNo(l10n, id, l10n.findSpeaksYes, l10n.findSpeaksNo),
      FigureFind.tags => tagSpelling(tags, id),
      FigureFind.colour => switch (
            ColourWord.values.where((w) => w.name == id).firstOrNull) {
          final word? => colourWordLabel(l10n, word),
          null => id,
        },
      FigureFind.size => switch (
            SizeClass.values.where((s) => s.name == id).firstOrNull) {
          final size? => sizeClassLabel(l10n, size),
          null => id,
        },
      FigureFind.parts => switch (id) {
          FigureFind.mouth => l10n.findPartsMouth,
          FigureFind.parts => l10n.findPartsParts,
          _ => l10n.findPartsNone,
        },
      FigureFind.named => _yesNo(l10n, id, l10n.findNamedYes, l10n.findNamedNo),
      FigureFind.used => _yesNo(l10n, id, l10n.findUsedYes, l10n.findUsedNo),
      FigureFind.picture => pictures[id] ?? l10n.libraryOtherDrawing,
      _ => switch (categories[group]) {
          final category? => tagWordLabel(l10n, category, id),
          null => id,
        },
    },
    sort: (id) => switch (id) {
      FigureFind.newest => l10n.findSortDate,
      FigureFind.name => l10n.findName,
      FigureFind.mostUsed => l10n.findSortUsed,
      FigureFind.biggest => l10n.findSize,
      _ => id,
    },
    grouping: (id) => switch (id) {
      FigureFind.byPicture => l10n.findGroupPicture,
      FigureFind.byTag => l10n.findGroupTag,
      FigureFind.byStory => l10n.findHasStory,
      _ => id,
    },
    namedInMarks: {
      FigureFind.picture,
      FigureFind.tags,
      FigureFind.role,
      FigureFind.colour,
      FigureFind.size,
      ...categories.keys,
    },
    quick: (group: FigureFind.used, choice: FigureFind.no),
  );
}

/// The described words of [pictures] as the family reads them, by their key: a word of a fixed
/// list in the app's language, any other as the AI spelled it.
Map<String, String> pictureWordLabels(
        AppLocalizations l10n, Iterable<PictureListing> pictures) =>
    {
      for (final p in pictures)
        for (final MapEntry(key: category, value: words)
            in (p.description?.tags.words ??
                    const <TagCategory, List<String>>{})
                .entries)
          for (final word in words)
            tagKey(word): tagWordLabel(l10n, category, word),
    };

/// The labels of the Pictures tab's fields ([pictureFields]); a described word by [words]
/// ([pictureWordLabels]).
FindLabels pictureFindLabels(AppLocalizations l10n,
        {Map<String, String> words = const {}}) =>
    FindLabels(
      target: (id) => switch (id) {
        PictureFind.title => l10n.findTitle,
        PictureFind.summary => l10n.findSummary,
        PictureFind.tags => l10n.findTags,
        PictureFind.figures => l10n.findFigureNames,
        _ => id,
      },
      group: (id) => switch (id) {
        PictureFind.aiLooked => l10n.findAiLooked,
        PictureFind.figuresCut => l10n.findFiguresCut,
        PictureFind.stageSet => l10n.findHasStageSet,
        PictureFind.story => l10n.findHasStory,
        PictureFind.made => l10n.findMade,
        PictureFind.tags => l10n.findTags,
        _ => id,
      },
      choice: (group, id) => switch (group) {
        PictureFind.aiLooked =>
          _yesNo(l10n, id, l10n.findAiLookedYes, l10n.findAiLookedNo),
        PictureFind.figuresCut =>
          _yesNo(l10n, id, l10n.findFiguresCutYes, l10n.findFiguresCutNo),
        PictureFind.stageSet =>
          _yesNo(l10n, id, l10n.findHasStageSetYes, l10n.findHasStageSetNo),
        PictureFind.story =>
          _yesNo(l10n, id, l10n.findHasStoryYes, l10n.findHasStoryNo),
        PictureFind.made => l10n.findNothingMade,
        PictureFind.tags => words[id] ?? id,
        _ => id,
      },
      sort: (id) => switch (id) {
        PictureFind.newest => l10n.findSortDate,
        PictureFind.title => l10n.findTitle,
        PictureFind.mostFigures => l10n.findSortFigures,
        _ => id,
      },
      grouping: (id) => switch (id) {
        PictureFind.byDay => l10n.findGroupDay,
        PictureFind.byTag => l10n.findGroupTag,
        _ => id,
      },
      namedInMarks: {PictureFind.tags},
      quick: (group: PictureFind.made, choice: PictureFind.nothing),
    );
