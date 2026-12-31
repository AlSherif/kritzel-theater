// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/editor/editor.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show KritzelButton;
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_usage.dart';
import '../../audio/recordings/recording_fakes.dart';
import '../../editor/editor_fakes.dart';
import 'screen_golden.dart';

/// The goldens of the story editor and its sheets (plan design-stories-editor, plan 10's
/// "Checks for a converted screen"): the editor's lines, a line opened and the record sheet in
/// the kids' preset at a phone's and a tablet's size, and the editor (the group's main screen)
/// in every other preset. The story is the made-up fox story of the editor's tests; nothing
/// shown comes from a drawing.
void main() {
  late FakeStoryLibrary stories;

  setUp(() {
    stories = FakeStoryLibrary()
      ..storiesById[const StoryId('s1')] = editableStory();
  });

  List<Override> overrides() => [
        storyLibraryProvider.overrideWithValue(stories),
        ...recordingOverrides(FakeRecordingLibrary()),
        recordingUsageProvider.overrideWithValue(FakeUsage({})),
        ...storyStageOverrides(FakeStage()),
        ...storyEditingOverrides(const EditorStoryEditing()),
      ];

  Finder key(String value) => find.byKey(ValueKey(value));

  /// The editor of the fox story at [size] in [preset].
  Future<void> open(WidgetTester tester, Size size,
      {String preset = 'kids'}) async {
    await pumpScreen(tester,
        size: size,
        preset: preset,
        overrides: overrides(),
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => Center(
              child: KritzelButton(
                key: const ValueKey('openEditor'),
                label: 'Edit',
                onPressed: () => ref
                    .read(storyEditingProvider)
                    .edit(context, const StoryId('s1')),
              ),
            ),
          ),
        ));
    await tester.pumpAndSettle();
    await tester.tap(key('openEditor'));
    await tester.pumpAndSettle();
    expect(key('editorLines'), findsOneWidget);
  }

  const sizes = [('phone', screenPhone), ('tablet', screenTablet)];

  for (final (name, size) in sizes) {
    testWidgets(
        'the story editor, its lines, a line and the record sheet, '
        'kids, $name', (tester) async {
      await open(tester, size);
      await expectScreenGolden(tester, 'screen_story_editor_kids_$name');

      await tester.tap(key('editorLine-1'));
      await tester.pumpAndSettle();
      expect(key('editorLineSheet'), findsOneWidget);
      await expectScreenGolden(tester, 'screen_story_editor_line_kids_$name');

      await tester.tap(key('editorRecord'));
      await tester.pumpAndSettle();
      expect(key('recordStart'), findsOneWidget);
      await expectScreenGolden(tester, 'screen_record_sheet_kids_$name');
    });
  }

  testWidgets('the story editor held sideways, kids, phone', (tester) async {
    await open(tester, screenPhoneLandscape);
    await expectScreenGolden(tester, 'screen_story_editor_kids_phone_wide');
  });

  for (final preset in const ['little', 'teens', 'grown']) {
    testWidgets('the story editor, $preset, phone', (tester) async {
      await open(tester, screenPhone, preset: preset);
      await expectScreenGolden(tester, 'screen_story_editor_${preset}_phone');
    });
  }
}
