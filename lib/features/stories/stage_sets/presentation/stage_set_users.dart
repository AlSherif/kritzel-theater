// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../../../core/widgets/used_in.dart';

/// The stories that use any of [resources] (stage sets or screens), each once, in order; a
/// failing answer counts as none.
Future<List<ResourceUse>> storiesUsing(
    ResourceUsage usage, Iterable<ResourceRef> resources) async {
  final found = <ResourceRef, ResourceUse>{};
  for (final resource in resources) {
    try {
      for (final use in await usage.usesOf(resource)) {
        if (use.user.kind == ResourceKind.story) {
          found.putIfAbsent(use.user, () => use);
        }
      }
    } catch (_) {
      // Unknown users: nobody is named.
    }
  }
  return [...found.values];
}

/// The "Used in …" line of a delete dialog for [uses] (plan story-store, Decision 5); null for
/// none.
String? usedInDetail(AppLocalizations l10n, List<ResourceUse> uses) =>
    usedInText(l10n, [for (final u in uses) u.title ?? l10n.storyUnnamed]);
