// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/create_story_choices.dart';

/// The way of creating a story chosen last on this device, and each way's library switch (the
/// maker's included).
final createStoryChoicesProvider =
    Provider<CreateStoryChoices>((ref) => CreateStoryChoices());
