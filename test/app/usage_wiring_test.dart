// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/usage_wiring.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_sets_providers.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

final class _Usage implements ResourceUsage {
  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) async => const [];

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(
          ResourceKind kind) async =>
      const {};
}

void main() {
  test('without the wiring nobody uses anything', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(resourceUsageProvider), isA<NoResourceUsage>());
    expect(container.read(stageSetUsageProvider), isA<NoResourceUsage>());
  });

  test('the wiring gives drawings and the stage sets the stories\' answer', () {
    final answer = _Usage();
    final container = ProviderContainer(overrides: [
      ...usageOverrides(),
      storiesResourceUsageProvider.overrideWithValue(answer),
    ]);
    addTearDown(container.dispose);
    expect(container.read(resourceUsageProvider), same(answer));
    expect(container.read(stageSetUsageProvider), same(answer));
  });
}
