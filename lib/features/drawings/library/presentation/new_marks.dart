// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/new_pill.dart';

/// Since when a thing counts as made in this app run: the first read (the app shell reads it
/// at start), or the last [NewSince.restart] (after the sample pack was installed, so the
/// samples are not "new"). Nothing is stored (plan item-pages-and-links, Decision 8).
final newSinceProvider = NotifierProvider<NewSince, DateTime>(NewSince.new);

class NewSince extends Notifier<DateTime> {
  @override
  DateTime build() => DateTime.now();

  /// Things made until now are not new.
  void restart() => state = DateTime.now();
}

/// The things opened in this app run: they have lost their "New" mark.
final openedItemsProvider =
    NotifierProvider<OpenedItems, Set<ResourceRef>>(OpenedItems.new);

class OpenedItems extends Notifier<Set<ResourceRef>> {
  @override
  Set<ResourceRef> build() => const {};

  void opened(ResourceRef item) {
    if (!state.contains(item)) state = {...state, item};
  }
}

/// [item]'s page is being opened: its "New" mark goes. Called by the page's opener.
void markOpened(BuildContext context, ResourceRef item) =>
    ProviderScope.containerOf(context, listen: false)
        .read(openedItemsProvider.notifier)
        .opened(item);

/// A library tile ([child]) with the "New" mark while [item], made at [createdAt], was made in
/// this app run and not opened yet.
class NewMark extends ConsumerWidget {
  const NewMark(
      {super.key,
      required this.item,
      required this.createdAt,
      required this.child});

  final ResourceRef item;
  final DateTime createdAt;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => NewPill(
      show: !createdAt.isBefore(ref.watch(newSinceProvider)) &&
          !ref.watch(openedItemsProvider).contains(item),
      child: child);
}
