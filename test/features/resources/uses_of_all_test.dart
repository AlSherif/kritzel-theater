// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

import '../../support/fake_usage.dart';

/// Fails for one resource.
final class _Failing implements ResourceUsage {
  _Failing(Map<ResourceRef, List<ResourceUse>> uses) : _usage = FakeUsage(uses);

  final FakeUsage _usage;

  @override
  Stream<void> get changes => _usage.changes;

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) => resource.id == 'bad'
      ? Future.error(StateError('no'))
      : _usage.usesOf(resource);

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(ResourceKind kind) =>
      _usage.allUses(kind);
}

void main() {
  const story = ResourceUse(ResourceRef(ResourceKind.story, 's'), 'Story');
  const set = ResourceUse(ResourceRef(ResourceKind.stageSet, 'm'), 'Meadow');
  const a = ResourceRef(ResourceKind.figure, 'a');
  const b = ResourceRef(ResourceKind.figure, 'b');

  test('every user once, in order; a failing answer names nobody', () async {
    final usage = _Failing({
      a: [set, story],
      b: [story],
    });
    expect(
        await usesOfAll(
            usage, [a, b, const ResourceRef(ResourceKind.figure, 'bad')]),
        [set, story]);
  });

  test('only the kinds asked for', () async {
    final usage = FakeUsage({
      a: [set, story],
    });
    expect(await usesOfAll(usage, [a], kinds: const {ResourceKind.story}),
        [story]);
    expect(await usesOfAll(usage, const []), isEmpty);
  });
}
