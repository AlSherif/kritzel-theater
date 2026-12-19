// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/resources/resources.dart';

/// A [ResourceUsage] that answers from a fixed map (a plate also finds the figure entry of its
/// id); [change] replaces it and lets the views reload; [asked] records the questions.
final class FakeUsage implements ResourceUsage {
  FakeUsage(this.uses);

  Map<ResourceRef, List<ResourceUse>> uses;
  final asked = <ResourceRef>[];
  final _changes = StreamController<void>.broadcast();

  void change(Map<ResourceRef, List<ResourceUse>> uses) {
    this.uses = uses;
    _changes.add(null);
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) async {
    asked.add(resource);
    return uses[resource] ??
        uses[ResourceRef(
            resource.kind == ResourceKind.plate
                ? ResourceKind.figure
                : resource.kind,
            resource.id)] ??
        const [];
  }

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(
          ResourceKind kind) async =>
      {
        for (final MapEntry(:key, :value) in uses.entries)
          if (key.kind == kind) key: value,
      };
}
