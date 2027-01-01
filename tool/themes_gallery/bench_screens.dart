// SPDX-License-Identifier: AGPL-3.0-or-later

/// One screen in the look that the speed check measures (plan design-speed-check): what its
/// visits are counted by ([id], the `screenId` of its `ScreenHeading`), the widget that builds
/// it and the plan that gave it the look.
class BenchScreen {
  const BenchScreen(this.id, this.widget, this.source, this.plan,
      {this.pictures = false, this.parents = false, this.part});

  /// The screen's id in the visit log.
  final String id;

  /// The widget (or the opener) that shows the screen.
  final String widget;

  /// The file it is in.
  final String source;

  /// The plan that converted it.
  final String plan;

  /// Whether a picture is the point of the screen (the grown-ups' graphite "by content").
  final bool pictures;

  /// Whether it is in the parents' area: drawn in the grown-ups' line look whatever preset the
  /// family chose, so the bench measures it once.
  final bool parents;

  /// A part of the screen [id] that is measured by itself (a tab, a dialog on it, a state).
  final String? part;

  /// What the bench's lines call it.
  String get name => part == null ? id : '$id:$part';
}

/// The bench's screen list: every screen of the app in the look, in the order the design plans
/// converted them. Each design plan adds its screens here (the "Checks for a converted
/// screen" of plan design-home-library); the screens bench of plan design-speed-check
/// (`tool/screens_bench_main.dart`) walks the list, and
/// `test/tool/screens_bench_test.dart` fails for a screen with a heading that is not in it.
const benchScreens = <BenchScreen>[
  BenchScreen(
      'lookFirstStart',
      'LookFirstStart',
      'lib/features/themes/settings/presentation/look_first_start.dart',
      'look-setting'),
  BenchScreen('home', 'StartScreen', 'lib/app/app.dart', 'design-home-library',
      pictures: true),
  BenchScreen('library', 'LibraryHomeScreen',
      'lib/app/library_home_screen.dart', 'design-home-library',
      pictures: true, part: 'stories'),
  BenchScreen('library', 'LibraryHomeScreen',
      'lib/app/library_home_screen.dart', 'design-home-library',
      pictures: true, part: 'images'),
  BenchScreen('library', 'LibraryHomeScreen',
      'lib/app/library_home_screen.dart', 'design-home-library',
      pictures: true, part: 'figures'),
  BenchScreen('library', 'LibraryHomeScreen',
      'lib/app/library_home_screen.dart', 'design-home-library',
      pictures: true, part: 'stageSets'),
  BenchScreen('library', 'LibraryHomeScreen',
      'lib/app/library_home_screen.dart', 'design-home-library',
      pictures: true, part: 'sounds'),
  BenchScreen(
      'figurePage',
      'openFigureSheet',
      'lib/features/drawings/library_tabs/presentation/figures_tab.dart',
      'design-home-library'),
  BenchScreen(
      'picturePage',
      'PicturePage',
      'lib/features/drawings/library_tabs/presentation/picture_page.dart',
      'design-home-library',
      pictures: true),
  BenchScreen(
      'findParts',
      'FindPartsScreen',
      'lib/features/drawings/library_tabs/presentation/find_parts_screen.dart',
      'design-home-library',
      pictures: true),
  BenchScreen(
      'stageSetPage',
      'StageSetPage',
      'lib/features/stories/stage_sets/presentation/stage_set_page.dart',
      'design-home-library',
      pictures: true),
  BenchScreen(
      'storyPage',
      'StoryPage',
      'lib/features/stories/library/presentation/story_page.dart',
      'design-home-library',
      pictures: true),
  BenchScreen(
      'soundPage',
      'SoundPage',
      'lib/features/audio/recordings/presentation/sound_page.dart',
      'design-home-library'),
  BenchScreen(
      'madeTogether',
      'MadeTogetherScreen',
      'lib/features/stories/one_tap/presentation/made_together_screen.dart',
      'design-home-library'),
  BenchScreen(
      'scan',
      'ScanScreen',
      'lib/features/drawings/scanning/presentation/scan_screen.dart',
      'design-scan',
      pictures: true),
  BenchScreen(
      'paperCrop',
      'askPaperCorners',
      'lib/features/drawings/scanning/presentation/paper_crop_screen.dart',
      'design-scan',
      pictures: true),
  BenchScreen(
      'findFigures',
      'findFiguresIn',
      'lib/features/drawings/scanning/presentation/find_figures_step.dart',
      'design-scan',
      pictures: true),
  BenchScreen(
      'scanWhatNext',
      'WhatNextScreen',
      'lib/features/drawings/scanning/presentation/what_next_screen.dart',
      'design-scan',
      pictures: true),
  BenchScreen(
      'aiResults',
      'AiResultsPager',
      'lib/features/drawings/ai_scan/presentation/ai_results_pager.dart',
      'design-scan',
      pictures: true),
  BenchScreen(
      'review',
      'FigureReviewScreen',
      'lib/features/drawings/review/presentation/review_screen.dart',
      'design-scan',
      pictures: true),
  BenchScreen(
      'createStory',
      'CreateStoryScreen',
      'lib/features/stories/one_tap/presentation/create_story_screen.dart',
      'design-stories-editor'),
  BenchScreen(
      'oneTap',
      'OneTapScreen',
      'lib/features/stories/one_tap/presentation/one_tap_screen.dart',
      'design-stories-editor',
      pictures: true),
  BenchScreen(
      'oneTapIdea',
      'OneTapScreen',
      'lib/features/stories/one_tap/presentation/one_tap_screen.dart',
      'design-stories-editor'),
  BenchScreen(
      'storyMaker',
      'StoryMakerScreen',
      'lib/features/stories/maker/presentation/story_maker_screen.dart',
      'design-stories-editor'),
  BenchScreen(
      'storyMaker',
      'StoryMakerScreen',
      'lib/features/stories/maker/presentation/story_maker_screen.dart',
      'design-stories-editor',
      part: 'writing'),
  BenchScreen(
      'storyReview',
      'StoryReviewScreen',
      'lib/features/stories/maker/presentation/story_review_screen.dart',
      'design-stories-editor'),
  BenchScreen(
      'translateStory',
      'TranslateStoryScreen',
      'lib/features/stories/maker/presentation/translate_story_screen.dart',
      'design-stories-editor'),
  BenchScreen(
      'aiWishes',
      'AiWishesScreen',
      'lib/features/stories/ai_wishes/presentation/ai_wishes_screen.dart',
      'design-stories-editor'),
  BenchScreen(
      'stageSetEditor',
      'StageSetEditorScreen',
      'lib/features/stories/stage_sets/presentation/stage_set_editor_screen.dart',
      'design-stories-editor',
      pictures: true),
  BenchScreen(
      'stageSetEditor',
      'showAddSceneDialog',
      'lib/features/stories/stage_sets/presentation/add_scene_dialog.dart',
      'design-stories-editor',
      pictures: true,
      part: 'addScene'),
  BenchScreen(
      'stageSetFromImage',
      'StageSetFromImageScreen',
      'lib/features/stories/stage_sets/presentation/stage_set_from_image_screen.dart',
      'design-stories-editor',
      pictures: true),
  BenchScreen(
      'storyEditor',
      'StoryEditorScreen',
      'lib/features/editor/presentation/story_editor_screen.dart',
      'design-stories-editor',
      pictures: true),
  BenchScreen('settings', 'SettingsScreen', 'lib/app/settings_screen.dart',
      'design-settings-theater',
      parents: true),
  BenchScreen('lookSettings', 'LookSettingsScreen',
      'lib/app/look_settings_screen.dart', 'design-settings-theater',
      parents: true),
  BenchScreen(
      'stageSettings',
      'StageSettingsScreen',
      'lib/features/theater/stage/presentation/stage_settings_screen.dart',
      'design-settings-theater',
      parents: true),
  BenchScreen('soundAndSpeech', 'SoundAndSpeechScreen',
      'lib/app/sound_and_speech_screen.dart', 'design-settings-theater',
      parents: true),
  BenchScreen(
      'aiSettings',
      'AiSettingsScreen',
      'lib/features/ai_access/settings/presentation/ai_settings_screen.dart',
      'design-settings-theater',
      parents: true),
  BenchScreen(
      'aiModelPicker',
      'ModelPicker',
      'lib/features/ai_access/settings/presentation/model_picker.dart',
      'design-settings-theater',
      parents: true),
  BenchScreen('about', 'AboutScreen', 'lib/app/about_screen.dart',
      'design-settings-theater',
      parents: true),
  BenchScreen('licences', 'LicencesScreen', 'lib/app/licences_screen.dart',
      'design-settings-theater',
      parents: true),
  BenchScreen('licenceTexts', '_LicenceTexts', 'lib/app/licences_screen.dart',
      'design-settings-theater',
      parents: true),
  BenchScreen('developer', 'DeveloperScreen',
      'lib/app/developer/developer_screen.dart', 'design-settings-theater',
      parents: true),
  BenchScreen(
      'tryOnStage',
      'TryOnStageScreen',
      'lib/features/theater/performance/presentation/try_on_stage_screen.dart',
      'design-settings-theater',
      pictures: true),
  BenchScreen('oneTapPick', 'pickPicturesForOneTap',
      'lib/app/one_tap_wiring.dart', 'design-settings-theater',
      pictures: true),
  BenchScreen('home', 'ParentGateDialog', 'lib/core/widgets/parent_gate.dart',
      'design-settings-theater',
      part: 'parentGate'),
  BenchScreen(
      'theater',
      'TheaterScreen',
      'lib/features/theater/stage/presentation/theater_screen.dart',
      'design-settings-theater',
      pictures: true),
];
