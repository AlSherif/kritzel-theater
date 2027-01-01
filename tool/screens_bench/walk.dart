// SPDX-License-Identifier: AGPL-3.0-or-later

// How the screens bench opens each screen of `tool/themes_gallery/bench_screens.dart` and what
// it does on it (plan design-speed-check, T1).

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/app/about_screen.dart';
import 'package:kritzel_theater/app/developer/developer_screen.dart';
import 'package:kritzel_theater/app/item_links.dart';
import 'package:kritzel_theater/app/library_home_screen.dart';
import 'package:kritzel_theater/app/licences_screen.dart';
import 'package:kritzel_theater/app/look_settings_screen.dart';
import 'package:kritzel_theater/app/made_together_wiring.dart';
import 'package:kritzel_theater/app/one_tap_wiring.dart';
import 'package:kritzel_theater/app/settings_screen.dart';
import 'package:kritzel_theater/app/sound_and_speech_screen.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart'
    show AiModelSlot;
import 'package:kritzel_theater/features/ai_access/settings/presentation/ai_settings_screen.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/model_picker.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_results_pager.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library_tabs/presentation/find_parts_screen.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:kritzel_theater/features/drawings/scanning/presentation/what_next_screen.dart';
import 'package:kritzel_theater/features/editor/editor.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/story_review_screen.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/translate_story_screen.dart';
import 'package:kritzel_theater/features/stories/one_tap/one_tap.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_editor_screen.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryMaking;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import 'frames.dart';
import 'library.dart';

/// Opens a screen from [context] (a blank page of the app). Not awaited to its end: a screen's
/// future completes when it is closed.
typedef Open = FutureOr<void> Function(BuildContext context, BenchLibrary it);

void _push(BuildContext context, Widget screen) =>
    unawaited(Navigator.of(context).push(themedRoute<void>((_) => screen)));

ProviderContainer _container(BuildContext context) =>
    ProviderScope.containerOf(context, listen: false);

Open _tab(LibraryTab tab) => (context, it) {
      _container(context).read(libraryTabProvider.notifier).choose(tab);
      _push(context, const LibraryHomeScreen());
    };

Open _item(ResourceKind kind, String Function(BenchLibrary it) id) =>
    (context, it) => unawaited(openItem(context, ResourceRef(kind, id(it))));

Future<Story> _story(BuildContext context) async => (await _container(context)
    .read(storyLibraryProvider)
    .story(BenchLibrary.story))!;

Future<void> _openStageSetEditor(BuildContext context, BenchLibrary _) async {
  final sets =
      await _container(context).read(stageSetCatalogProvider).stageSets();
  final set = sets.firstWhere((s) => s.id == BenchLibrary.stageSet);
  if (context.mounted) _push(context, StageSetEditorScreen(stageSet: set));
}

/// How each screen of the list is opened, by [BenchScreen.name]. `home` is the app's first
/// screen and isn't opened.
final Map<String, Open> openers = {
  'lookFirstStart': (context, it) => _push(context, const LookFirstStart()),
  for (final tab in LibraryTab.values) 'library:${tab.name}': _tab(tab),
  'figurePage': _item(ResourceKind.figure, (it) => 'sample-knights-0'),
  'picturePage': _item(ResourceKind.drawing, (it) => it.picture.id.value),
  'findParts': (context, it) =>
      _push(context, FindPartsScreen(drawing: it.picture)),
  'stageSetPage':
      _item(ResourceKind.stageSet, (it) => BenchLibrary.stageSet.value),
  'storyPage': _item(ResourceKind.story, (it) => BenchLibrary.story.value),
  'soundPage': _item(ResourceKind.recording, (it) => it.sound),
  'madeTogether': (context, it) => unawaited(openMadeTogetherPage(
      context, ResourceRef(ResourceKind.story, BenchLibrary.story.value))),
  'scan': (context, it) => _push(context, const ScanScreen()),
  'paperCrop': (context, it) => unawaited(askPaperCorners(
      context,
      PaperDetection(
          width: 1579,
          height: 1090,
          corners: PaperCorners.inset(1579, 1090, inset: 0.08),
          found: true,
          preview: it.jpeg))),
  'findFigures': (context, it) =>
      unawaited(findFiguresIn(context, it.fresh.id)),
  'scanWhatNext': (context, it) => _push(
      context,
      ScanWhatNextScreen(
          drawings: [it.picture.id], onMakeStageSet: makeStageSetDrafts)),
  'aiResults': (context, it) =>
      _push(context, AiResultsPager(drawings: [it.picture])),
  'review': (context, it) =>
      _push(context, FigureReviewScreen(drawings: [it.fresh])),
  'createStory': (context, it) => unawaited(openCreateStory(context)),
  'oneTap': (context, it) =>
      unawaited(openOneTap(context, FromPictures([it.picture.id]))),
  'oneTapIdea': (context, it) => _push(
      context, const OneTapScreen(language: 'en', making: StoryMaking.idea)),
  'storyMaker': (context, it) => unawaited(
      openStoryMaker(context, stageSets: const [BenchLibrary.stageSet])),
  'storyReview': (context, it) async {
    final story = await _story(context);
    if (context.mounted) unawaited(openStoryInReview(context, story));
  },
  'translateStory': (context, it) async {
    final story = await _story(context);
    if (context.mounted) unawaited(openTranslateStory(context, story));
  },
  'aiWishes': (context, it) => _push(context, const AiWishesScreen()),
  'stageSetEditor': _openStageSetEditor,
  'stageSetFromImage': (context, it) =>
      _push(context, StageSetFromImageScreen(drawing: it.picture.id)),
  'storyEditor': (context, it) =>
      _push(context, const StoryEditorScreen(story: BenchLibrary.story)),
  'settings': (context, it) => _push(context, const SettingsScreen()),
  'lookSettings': (context, it) => _push(context, const LookSettingsScreen()),
  'stageSettings': (context, it) => _push(context, const StageSettingsScreen()),
  'soundAndSpeech': (context, it) =>
      _push(context, const SoundAndSpeechScreen()),
  'aiSettings': (context, it) => _push(context, const AiSettingsScreen()),
  'aiModelPicker': (context, it) =>
      _push(context, const ModelPicker(AiModelSlot.vision)),
  'about': (context, it) => _push(context, const AboutScreen()),
  'licences': (context, it) => _push(context, const LicencesScreen()),
  'developer': (context, it) => _push(context, const DeveloperScreen()),
  'tryOnStage': (context, it) =>
      _push(context, TryOnStageScreen(choice: ImageShow(it.picture.id))),
  'oneTapPick': (context, it) => unawaited(pickPicturesForOneTap(context)),
  'theater': (context, it) => unawaited(_container(context)
      .read(storyStageProvider)
      .playStory(context, BenchLibrary.story)),
};

/// The parts of the list that are reached by a tap on a screen that is open and still: the
/// screen's name and what is tapped there.
final Map<String, (String, Future<void> Function(BuildContext context))> steps =
    {
  'storyMaker:writing': ('storyMaker', (_) => tapKey('makerWrite')),
  'stageSetEditor:addScene': (
    'stageSetEditor',
    (_) => tapKey('stageSetAddScreen')
  ),
  'licenceTexts': ('licences', (_) => tapKey('licence-flutter')),
  // over a plain page: the gate's own frames, not the screen's below it
  'home:parentGate': (
    '',
    (context) async =>
        unawaited(confirmByParent(context, action: 'Open the settings?'))
  ),
};

/// What is dragged on a screen: a tap first where it needs one, then the drag.
final Map<String, (String?, String)> drags = {
  'paperCrop': (null, 'scanCorner0'),
  'review': ('tool-brushAdd', 'reviewCanvas'),
  'stageSetEditor': (null, 'stageSetFigure-0'),
};
