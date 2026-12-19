// SPDX-License-Identifier: AGPL-3.0-or-later

import 'resource_ref.dart';

/// One user of a resource (ADR-0020, plan story-store): the [user] (a stage set or a story) and
/// its [title] as the family named it (null: untitled).
final class ResourceUse {
  const ResourceUse(this.user, this.title);

  final ResourceRef user;
  final String? title;

  @override
  bool operator ==(Object other) =>
      other is ResourceUse && other.user == user && other.title == title;

  @override
  int get hashCode => Object.hash(user, title);

  @override
  String toString() => 'ResourceUse($user, $title)';
}

/// Where a resource is used (ADR-0020; the resources spike's decision 5): asked by the module
/// that owns the resource (before a delete, for "Used in" and grouped views), answered by the
/// modules that use resources (today `stories`: its stage sets and stories), wired by the
/// composition root. A screen's reference is `<stageSetId>/<screenId>`.
abstract interface class ResourceUsage {
  /// Emits when uses may have changed, so views can reload.
  Stream<void> get changes;

  /// The users of [resource], each once, newest first per kind of user.
  Future<List<ResourceUse>> usesOf(ResourceRef resource);

  /// Every used resource of [kind], with its users (as [usesOf]); unused ones are left out.
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(ResourceKind kind);
}

/// [ResourceUsage] when nothing is wired in: nothing is used.
final class NoResourceUsage implements ResourceUsage {
  const NoResourceUsage();

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) async => const [];

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(
          ResourceKind kind) async =>
      const {};
}
