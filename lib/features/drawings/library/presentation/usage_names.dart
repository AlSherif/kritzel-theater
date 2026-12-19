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

/// The users of every one of [resources], each once, in order; a failing answer counts as none
/// (the delete still asks the parent gate).
Future<List<ResourceUse>> usesOfAll(
    ResourceUsage usage, Iterable<ResourceRef> resources) async {
  final found = <ResourceRef, ResourceUse>{};
  for (final resource in resources) {
    try {
      for (final use in await usage.usesOf(resource)) {
        found.putIfAbsent(use.user, () => use);
      }
    } catch (_) {
      // Unknown users: the dialog just doesn't name them.
    }
  }
  return [...found.values];
}
