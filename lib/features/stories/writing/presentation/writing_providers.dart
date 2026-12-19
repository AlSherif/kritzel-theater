// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

import '../../stage_sets/stage_sets.dart';
import '../data/openrouter_script_author.dart';
import '../data/story_material.dart';
import '../domain/script_author.dart';

/// The writer (plan script-author): on `ai_access`'s gateway, the story slot.
final scriptAuthorProvider = Provider<ScriptAuthor>(
    (ref) => OpenRouterScriptAuthor(ref.watch(aiGatewayProvider)));

/// What a story brief names, read from the libraries into a story request.
final storyMaterialProvider = Provider<StoryMaterial>((ref) => StoryMaterial(
    ref.watch(figureCatalogProvider), ref.watch(stageSetLibraryProvider)));
