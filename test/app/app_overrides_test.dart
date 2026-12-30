// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app_overrides.dart';
import 'package:kritzel_theater/app/library_home_screen.dart' show visitLibrary;
import 'package:kritzel_theater/app/made_together_wiring.dart'
    show openMadeTogetherPage;
import 'package:kritzel_theater/app/one_tap_wiring.dart'
    show pickPicturesForOneTap, pickStageSetForOneTap;
import 'package:kritzel_theater/app/look_sound_wiring.dart'
    show FocusedLookSounds;
import 'package:kritzel_theater/app/store_build.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show AiAudience, AudienceRules, currentAudienceProvider;
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart'
    show CurrentAudienceNotifier, audiencePrefsProvider;
import 'package:kritzel_theater/features/ai_access/gateway/data/audience_prefs.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/editor/editor.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/show_stage.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart'
    show lookCatalogOf;
import 'package:kritzel_theater/features/theater/looks/looks.dart'
    show lookCatalogProvider, lookEntries;
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show AudienceLimits;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show SilentSounds, interfaceSoundsProvider;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kritzel_theater/features/theater/effects/domain/audience_limits.dart'
    show limitsFor;

// One wiring entry for the app (review D6): every port provider the composition root wires
// resolves to a wired implementation; unwired, each fails safe.

final class _Usage implements ResourceUsage {
  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) async => const [];

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(
          ResourceKind kind) async =>
      const {};
}

void main() {
  test('without the wiring every port fails safe', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(storyStageProvider), isA<UnwiredStoryStage>());
    expect(container.read(showStageProvider), isA<UnwiredShowStage>());
    expect(container.read(storyEditingProvider), isA<UnwiredStoryEditing>());
    // The writer gets no looks: it fails visibly instead of writing without them.
    expect(
        container.read(lookVocabularyProvider), isA<UnwiredLookVocabulary>());
    expect(
        () => container.read(lookVocabularyProvider).entries(LookAxis.weather),
        throwsStateError);
    // No trip into the library: the maker shows no button for it.
    expect(container.read(visitLibraryProvider), isNull);
    // The look has no sounds: silent, never an error.
    expect(container.read(interfaceSoundsProvider), isA<SilentSounds>());
    // No "Story in one tap" on a picture or a stage set, no library picker: no buttons.
    expect(container.read(storyInOneTapProvider), isNull);
    expect(container.read(stageSetOneTapProvider), isNull);
    expect(container.read(pickForOneTapProvider), isNull);
    // No "Made together": no row on the things' pages, "Play again" alone after a show.
    expect(container.read(drawingsMadeTogetherProvider), isNull);
    expect(container.read(storiesMadeTogetherProvider), isNull);
    expect(container.read(showEndDoorsProvider).edit, isNull);
    expect(container.read(showEndDoorsProvider).madeTogether, isNull);
    for (final usage in [
      container.read(resourceUsageProvider),
      container.read(stageSetUsageProvider),
      container.read(recordingUsageProvider),
    ]) {
      expect(usage, isNot(isA<NoResourceUsage>()));
      await expectLater(
          usage.usesOf(const ResourceRef(ResourceKind.figure, 'f')),
          throwsStateError);
    }
  });

  test('appOverrides wires every port provider', () {
    final answer = _Usage();
    final container = ProviderContainer(overrides: [
      ...appOverrides(storeBuild: StoreBuild.play),
      storiesResourceUsageProvider.overrideWithValue(answer),
    ]);
    addTearDown(container.dispose);
    final stage = container.read(storyStageProvider);
    expect(stage, isA<TheaterStoryStage>());
    expect(container.read(showStageProvider), same(stage));
    expect(container.read(storyEditingProvider), isA<EditorStoryEditing>());
    expect(
        container.read(lookVocabularyProvider), isA<TheaterLookVocabulary>());
    expect(container.read(visitLibraryProvider), same(visitLibrary));
    expect(container.read(interfaceSoundsProvider), isA<FocusedLookSounds>());
    // "Story in one tap" from a picture, a stage set and the library's pickers.
    expect(container.read(storyInOneTapProvider), isNotNull);
    expect(container.read(stageSetOneTapProvider), isNotNull);
    expect(container.read(pickForOneTapProvider)?.pictures,
        same(pickPicturesForOneTap));
    expect(container.read(pickForOneTapProvider)?.stageSet,
        same(pickStageSetForOneTap));
    // "Made together": one door for the things' pages, and the end of a show's ways on.
    expect(container.read(drawingsMadeTogetherProvider),
        same(openMadeTogetherPage));
    expect(container.read(storiesMadeTogetherProvider),
        same(openMadeTogetherPage));
    expect(container.read(showEndDoorsProvider).edit, isNotNull);
    expect(container.read(showEndDoorsProvider).madeTogether, isNotNull);
    expect(container.read(resourceUsageProvider), same(answer));
    expect(container.read(stageSetUsageProvider), same(answer));
    expect(container.read(recordingUsageProvider), same(answer));
  });

  test('the wired writer reads the bundled looks', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final container =
        ProviderContainer(overrides: appOverrides(storeBuild: StoreBuild.play));
    addTearDown(container.dispose);
    final weather =
        await container.read(lookVocabularyProvider).entries(LookAxis.weather);
    expect(weather.map((e) => '${e.id}'), contains('stormy'));
  });

  test(
      'an override of the look catalog reaches the stage and the writer alike '
      '(review "Lighting & looks", F5)', () async {
    final mine = lookCatalogOf(const {});
    final container = ProviderContainer(overrides: [
      ...appOverrides(storeBuild: StoreBuild.play),
      lookCatalogProvider.overrideWith((ref) async => mine),
    ]);
    addTearDown(container.dispose);
    // The stage reads the provider before a show (TheaterScreen).
    expect(await container.read(lookCatalogProvider.future), same(mine));
    final vocabulary = container.read(lookVocabularyProvider);
    for (final axis in LookAxis.values) {
      expect([
        for (final e in await vocabulary.entries(axis)) '${e.id}'
      ], [
        for (final e in lookEntries(mine, axis)) '${e.id}'
      ], reason: '$axis');
    }
    expect((await vocabulary.entries(LookAxis.weather)).map((e) => '${e.id}'),
        isNot(contains('stormy')));
  });

  test(
      'a show without a story plays for the family\'s audience setting, an '
      'unknown one as stored, an unreadable one for the little ones', () async {
    SharedPreferences.setMockInitialValues({});
    // Unwired: the safe side.
    final bare = ProviderContainer();
    addTearDown(bare.dispose);
    expect(await bare.read(showAudienceProvider)(), StoryAudience.little);

    Future<StoryAudience> wired(AudienceRules? rules) async {
      final container = ProviderContainer(overrides: [
        ...appOverrides(storeBuild: StoreBuild.play),
        currentAudienceProvider.overrideWith(() => _Audience(rules)),
      ]);
      addTearDown(container.dispose);
      return container.read(showAudienceProvider)();
    }

    for (final audience in AiAudience.known) {
      expect(await wired(AudienceRules(audience)), StoryAudience(audience.id));
    }
    expect(await wired(AudienceRules(const AiAudience('future'))),
        const StoryAudience('future'));
    expect(limitsFor(await wired(AudienceRules(const AiAudience('future')))),
        same(AudienceLimits.youngChildren));
    expect(await wired(null), StoryAudience.little);
    // The real preferences swallow a failed read (the gateway then writes as for kids): the
    // stage still plays soft.
    final broken = ProviderContainer(overrides: [
      ...appOverrides(storeBuild: StoreBuild.play),
      audiencePrefsProvider.overrideWithValue(
          AudiencePrefs(store: () async => throw StateError('no store'))),
    ]);
    addTearDown(broken.dispose);
    final unread = await broken.read(showAudienceProvider)();
    expect(limitsFor(unread), same(AudienceLimits.youngChildren));
    expect((await broken.read(currentAudienceProvider.future)).audience,
        AiAudience.child);

    // The default setting (nothing stored): kids, the normal stage.
    final fresh =
        ProviderContainer(overrides: appOverrides(storeBuild: StoreBuild.play));
    addTearDown(fresh.dispose);
    expect(await fresh.read(showAudienceProvider)(), StoryAudience.child);
  });

  test('appOverrides takes another stage for every stories screen', () {
    const stage = TheaterStoryStage();
    final container = ProviderContainer(
        overrides: appOverrides(storeBuild: StoreBuild.play, stage: stage));
    addTearDown(container.dispose);
    expect(container.read(storyStageProvider), same(stage));
    expect(container.read(showStageProvider), same(stage));
  });

  group('the store-only adapters (plan build-flavours)', () {
    // A stand-in for a store adapter (none exists yet).
    final adapter = storiesResourceUsageProvider.overrideWithValue(_Usage());
    List<Override> wired(StoreBuild build) =>
        appOverrides(storeBuild: build, storeWiring: [adapter]);

    test('the F-Droid build wires none of them', () {
      expect(wired(StoreBuild.fdroid), isNot(contains(adapter)));
      expect(wired(StoreBuild.fdroid),
          hasLength(appOverrides(storeBuild: StoreBuild.fdroid).length));
    });

    for (final build in [StoreBuild.play, StoreBuild.appStore]) {
      test('the ${build.name} build wires the store wiring\'s set', () {
        expect(wired(build), contains(adapter));
        expect(wired(build).last, same(adapter));
      });
    }

    test('lib/main.dart starts Play on Android and the App Store on iOS', () {
      expect(StoreBuild.ofStoreEntry(TargetPlatform.android), StoreBuild.play);
      expect(StoreBuild.ofStoreEntry(TargetPlatform.iOS), StoreBuild.appStore);
      expect(StoreBuild.fdroid.hasStoreServices, isFalse);
      expect(StoreBuild.play.hasStoreServices, isTrue);
      expect(StoreBuild.appStore.hasStoreServices, isTrue);
    });
  });

  test('an unwired usage stops a delete: usesOfAll fails on unknown', () async {
    const ref = ResourceRef(ResourceKind.figure, 'f');
    await expectLater(
        usesOfAll(const UnwiredResourceUsage(), [ref], failOnUnknown: true),
        throwsA(isA<UsageUnknown>()));
    // Without failOnUnknown (views that only name users) nobody is named.
    expect(await usesOfAll(const UnwiredResourceUsage(), [ref]), isEmpty);
  });
}

/// The audience setting with a fixed answer; null = it can't be read.
class _Audience extends CurrentAudienceNotifier {
  _Audience(this.rules);

  final AudienceRules? rules;

  @override
  Future<AudienceRules> build() async =>
      rules ?? (throw StateError('no preferences'));
}
