// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import '../features/drawings/drawings.dart' show drawingsMadeTogetherProvider;
import '../features/resources/resources.dart';
import '../features/stories/stories.dart'
    show
        StoryId,
        madeTogetherRouteName,
        oneTapRunningProvider,
        openMadeTogether,
        storiesMadeTogetherProvider,
        storyEditingProvider,
        thingsOfPictureProvider;
import '../features/theater/theater.dart'
    show ShowEndDoors, showEndDoorsProvider;
import 'item_links.dart' show itemRoutesProvider, libraryDoorsProvider;
import 'library_home_screen.dart' show openThingsOfPicture;

/// Opens "Made together" for [subject] (a picture or a story; ADR-0033, decision 5): the one
/// implementation behind the doors of the things' pages, the end of a show and home's "Carry
/// on". Like a thing's page, one that is already open below with only pages above it is
/// returned to (those pages close) instead of opened a second time. The page and its rules
/// are the stories module's (`stories/one_tap`).
Future<void> openMadeTogetherPage(
    BuildContext context, ResourceRef subject) async {
  final name = madeTogetherRouteName(subject);
  final routes = ProviderScope.containerOf(context, listen: false)
      .read(itemRoutesProvider);
  if (routes.canReturnTo(name)) {
    Navigator.of(context).popUntil((route) => route.settings.name == name);
    return;
  }
  await openMadeTogether(context, subject);
}

/// Wires the doors into "Made together" (plan made-together): the row on a picture's and a
/// figure's page (`drawings`, which may not know `stories`), on a stage set's and a story's
/// page (parts of `stories` below `one_tap`), and the end of a show (`theater`, which may know
/// neither the page nor the editor: "Edit" and "Made together" are doors of one kind), and the
/// door from its rows to a library tab filtered by the picture. Part of `appOverrides()`.
List<Override> madeTogetherOverrides() => [
      drawingsMadeTogetherProvider.overrideWithValue(openMadeTogetherPage),
      storiesMadeTogetherProvider.overrideWithValue(openMadeTogetherPage),
      // Not on a trip from the story maker, which is in a library already, nor while a one-tap
      // run goes on: this library could start a second one.
      thingsOfPictureProvider.overrideWith((ref) =>
          ref.watch(oneTapRunningProvider) ||
                  ref.watch(libraryDoorsProvider).onTrip
              ? null
              : openThingsOfPicture),
      showEndDoorsProvider.overrideWith((ref) => ShowEndDoors(
            edit: (context, story) =>
                ref.read(storyEditingProvider).edit(context, story),
            madeTogether: (BuildContext context, StoryId story) =>
                openMadeTogetherPage(
                    context, ResourceRef(ResourceKind.story, story.value)),
          )),
    ];
