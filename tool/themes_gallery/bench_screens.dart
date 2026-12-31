// SPDX-License-Identifier: AGPL-3.0-or-later

/// One screen in the look that the speed check measures (plan design-speed-check): what its
/// visits are counted by ([id], the `screenId` of its `ScreenHeading`), the widget that builds
/// it and the plan that gave it the look.
class BenchScreen {
  const BenchScreen(this.id, this.widget, this.source, this.plan,
      {this.pictures = false});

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
}

/// The bench's screen list: every screen converted to the look so far, in the order the design
/// plans converted them. Each design plan adds its screens here (the "Checks for a converted
/// screen" of plan design-home-library); the bench of plan design-speed-check walks the list.
const benchScreens = <BenchScreen>[
  BenchScreen('home', 'StartScreen', 'lib/app/app.dart', 'design-home-library',
      pictures: true),
  BenchScreen('library', 'LibraryHomeScreen',
      'lib/app/library_home_screen.dart', 'design-home-library',
      pictures: true),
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
      'design-settings-theater'),
  BenchScreen('lookSettings', 'LookSettingsScreen',
      'lib/app/look_settings_screen.dart', 'design-settings-theater'),
  BenchScreen(
      'stageSettings',
      'StageSettingsScreen',
      'lib/features/theater/stage/presentation/stage_settings_screen.dart',
      'design-settings-theater'),
  BenchScreen('soundAndSpeech', 'SoundAndSpeechScreen',
      'lib/app/sound_and_speech_screen.dart', 'design-settings-theater'),
  BenchScreen(
      'aiSettings',
      'AiSettingsScreen',
      'lib/features/ai_access/settings/presentation/ai_settings_screen.dart',
      'design-settings-theater'),
  BenchScreen(
      'aiModelPicker',
      'ModelPicker',
      'lib/features/ai_access/settings/presentation/model_picker.dart',
      'design-settings-theater'),
  BenchScreen('about', 'AboutScreen', 'lib/app/about_screen.dart',
      'design-settings-theater'),
  BenchScreen('licences', 'LicencesScreen', 'lib/app/licences_screen.dart',
      'design-settings-theater'),
  BenchScreen('developer', 'DeveloperScreen',
      'lib/app/developer/developer_screen.dart', 'design-settings-theater'),
  BenchScreen(
      'tryOnStage',
      'TryOnStageScreen',
      'lib/features/theater/performance/presentation/try_on_stage_screen.dart',
      'design-settings-theater',
      pictures: true),
  BenchScreen('oneTapPick', 'pickPicturesForOneTap',
      'lib/app/one_tap_wiring.dart', 'design-settings-theater',
      pictures: true),
];
