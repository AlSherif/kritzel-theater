// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';

import '../../../../core/l10n/app_localizations.dart';

/// The name a user of a resource shows with: its title, else the label of an untitled stage set
/// or story.
String useName(AppLocalizations l10n, ResourceUse use) =>
    use.title ??
    (use.user.kind == ResourceKind.stageSet
        ? l10n.stageSetUnnamed
        : l10n.storyUnnamed);
