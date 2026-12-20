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

/// [ResourceUsage] when nothing is wired in (the default of the modules' usage providers,
/// review D6): "where is this used" can't be answered, so every question fails
/// (`StateError('not wired')`) and a delete that asks first doesn't go ahead
/// ([usesOfAll] with `failOnUnknown`); views that only show uses show none. The composition
/// root wires the real answer (`lib/app/app_overrides.dart`).
final class UnwiredResourceUsage implements ResourceUsage {
  const UnwiredResourceUsage();

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) =>
      Future.error(StateError('not wired'));

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(ResourceKind kind) =>
      Future.error(StateError('not wired'));
}

/// Where a resource is used couldn't be found out ([usesOfAll] with `failOnUnknown`): a delete
/// doesn't go ahead.
final class UsageUnknown implements Exception {
  const UsageUnknown();

  @override
  String toString() => 'UsageUnknown';
}

/// The users of every one of [resources], each once, in order (review C9: the one loop the
/// modules that own resources share before a delete or a change); with [kinds] only users of
/// those kinds (e.g. only stories). A failing answer counts as none (the caller still asks the
/// parent gate, it just names nobody), unless [failOnUnknown]: then it throws [UsageUnknown],
/// as every delete asks (review D6: nothing is deleted without knowing its users).
Future<List<ResourceUse>> usesOfAll(
    ResourceUsage usage, Iterable<ResourceRef> resources,
    {Set<ResourceKind>? kinds, bool failOnUnknown = false}) async {
  final found = <ResourceRef, ResourceUse>{};
  for (final resource in resources) {
    try {
      for (final use in await usage.usesOf(resource)) {
        if (kinds == null || kinds.contains(use.user.kind)) {
          found.putIfAbsent(use.user, () => use);
        }
      }
    } catch (_) {
      if (failOnUnknown) throw const UsageUnknown();
      // Unknown users: nobody is named.
    }
  }
  return [...found.values];
}
