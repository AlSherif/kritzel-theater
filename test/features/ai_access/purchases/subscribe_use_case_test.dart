// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/purchases/domain/store_purchases.dart';
import 'package:kritzel_theater/features/ai_access/purchases/domain/subscribe_use_case.dart';
import 'package:kritzel_theater/features/ai_access/purchases/domain/subscription_view.dart';

import 'fake_store.dart';

void main() {
  late FakeStore store;
  late FakeConfirmation confirmation;
  late SubscriptionPurchases purchases;

  setUp(() {
    store = FakeStore();
    confirmation = FakeConfirmation(store.events);
    purchases = SubscriptionPurchases(
        store: store,
        confirmation: confirmation,
        productId: 'kritzel_ai_monthly',
        restoreWait: Duration.zero);
  });

  tearDown(() => purchases.dispose());

  group('subscribe', () {
    test('buys, confirms with the service, and only then finishes', () async {
      final outcome = await purchases.subscribe();
      expect(outcome.result, SubscribeResult.subscribed);
      expect(store.events,
          ['buy kritzel_ai_monthly', 'confirm jws-1', 'finish jws-1']);
      expect(confirmation.confirmed, [(StoreKind.appStore, 'jws-1')]);
    });

    test('leaves the purchase unfinished when the service does not confirm it',
        () async {
      confirmation.failWith = 'offline';
      final outcome = await purchases.subscribe();
      expect(outcome.result, SubscribeResult.notConfirmed);
      expect(outcome.problem, 'offline');
      expect(store.finished, isEmpty);
    });

    test('reports a cancel, a pending payment and a store error', () async {
      for (final (state, result) in [
        (PurchaseState.canceled, SubscribeResult.canceled),
        (PurchaseState.pending, SubscribeResult.pending),
        (PurchaseState.failed, SubscribeResult.failed),
      ]) {
        store.onBuy = (product) => [
              StorePurchase(
                  productId: product.id,
                  state: state,
                  verification: '',
                  needsFinish: false)
            ];
        expect((await purchases.subscribe()).result, result);
      }
      expect(confirmation.confirmed, isEmpty);
    });

    test('is unavailable when the store does not sell the product or is away',
        () async {
      store.products.clear();
      expect((await purchases.subscribe()).result, SubscribeResult.unavailable);
      store.isAvailable = false;
      expect((await purchases.subscribe()).result, SubscribeResult.unavailable);
      expect(store.events, isEmpty);
    });

    test('ignores updates for other products', () async {
      await purchases.start();
      store.emit([
        const StorePurchase(
            productId: 'other',
            state: PurchaseState.purchased,
            verification: 'x',
            needsFinish: true)
      ]);
      await pumpEventQueue();
      expect(confirmation.confirmed, isEmpty);
    });
  });

  group('the next start', () {
    test(
        'confirms and finishes what the store still waits for (Play), and the '
        'App Store\'s re-delivered unfinished transactions', () async {
      store.unfinishedPurchases = [
        const StorePurchase(
            productId: 'kritzel_ai_monthly',
            state: PurchaseState.purchased,
            verification: 'play-token',
            needsFinish: true)
      ];
      await purchases.start();
      expect(store.events, ['confirm play-token', 'finish play-token']);
      store.emit([
        const StorePurchase(
            productId: 'kritzel_ai_monthly',
            state: PurchaseState.purchased,
            verification: 'jws-unfinished',
            needsFinish: true)
      ]);
      await pumpEventQueue();
      expect(store.events.last, 'finish jws-unfinished');
    });

    test(
        'a transaction the service rejected is finished on the App Store, '
        'left for Google\'s refund on Play', () async {
      confirmation
        ..failWith = 'purchase_inactive'
        ..rejected = true;
      store.unfinishedPurchases = [
        const StorePurchase(
            productId: 'kritzel_ai_monthly',
            state: PurchaseState.purchased,
            verification: 'jws-ended',
            needsFinish: true)
      ];
      await purchases.start();
      expect(store.events.last, 'finish jws-ended');

      final play = FakeStore(store: StoreKind.googlePlay)
        ..unfinishedPurchases = [
          const StorePurchase(
              productId: 'kritzel_ai_monthly',
              state: PurchaseState.purchased,
              verification: 'token-ended',
              needsFinish: true)
        ];
      final onPlay = SubscriptionPurchases(
          store: play,
          confirmation: confirmation,
          productId: 'kritzel_ai_monthly');
      await onPlay.start();
      expect(play.finished, isEmpty);
      await onPlay.dispose();
    });

    test('a failed confirmation is retried on the next start', () async {
      final pending = const StorePurchase(
          productId: 'kritzel_ai_monthly',
          state: PurchaseState.purchased,
          verification: 'play-token',
          needsFinish: true);
      store.unfinishedPurchases = [pending];
      confirmation.failWith = 'unavailable';
      await purchases.start();
      expect(store.finished, isEmpty);
      await purchases.dispose();

      // The app starts again; the store still has it.
      confirmation.failWith = null;
      final again = SubscriptionPurchases(
          store: store,
          confirmation: confirmation,
          productId: 'kritzel_ai_monthly');
      await again.start();
      expect(store.finished, [pending]);
      await again.dispose();
    });
  });

  group('a renewal on Google Play', () {
    test('is fetched quietly once the stored period is over', () async {
      final play = FakeStore(store: StoreKind.googlePlay)
        ..restored = [
          const StorePurchase(
              productId: 'kritzel_ai_monthly',
              state: PurchaseState.restored,
              verification: 'token',
              needsFinish: false)
        ];
      final onPlay = SubscriptionPurchases(
          store: play,
          confirmation: confirmation,
          productId: 'kritzel_ai_monthly',
          restoreWait: Duration.zero);
      await onPlay.start();
      await onPlay.refreshRenewal(periodOver: false);
      expect(play.events, isEmpty);
      await onPlay.refreshRenewal(periodOver: true);
      expect(play.events, ['restore']);
      expect(confirmation.confirmed, [(StoreKind.googlePlay, 'token')]);
      await onPlay.dispose();
    });

    test(
        'is never asked for on the App Store, which hands renewals over itself',
        () async {
      await purchases.start();
      await purchases.refreshRenewal(periodOver: true);
      expect(store.events, isEmpty);
    });
  });

  group('restore', () {
    test('re-sends the active subscription to the service', () async {
      store.restored = [
        const StorePurchase(
            productId: 'kritzel_ai_monthly',
            state: PurchaseState.restored,
            verification: 'jws-active',
            needsFinish: false)
      ];
      final outcome = await purchases.restore();
      expect(outcome?.result, SubscribeResult.subscribed);
      expect(confirmation.confirmed, [(StoreKind.appStore, 'jws-active')]);
      expect(store.finished, isEmpty);
    });

    test('reports the active one among old, ended transactions', () async {
      final ended = FakeConfirmationByToken({'jws-old': 'purchase_inactive'});
      final restoring = SubscriptionPurchases(
          store: store,
          confirmation: ended,
          productId: 'kritzel_ai_monthly',
          restoreWait: Duration.zero);
      store.restored = [
        const StorePurchase(
            productId: 'kritzel_ai_monthly',
            state: PurchaseState.restored,
            verification: 'jws-active',
            needsFinish: false),
        const StorePurchase(
            productId: 'kritzel_ai_monthly',
            state: PurchaseState.restored,
            verification: 'jws-old',
            needsFinish: false),
      ];
      expect((await restoring.restore())?.result, SubscribeResult.subscribed);
      await restoring.dispose();
    });

    test('says when there was nothing to restore', () async {
      expect(await purchases.restore(), isNull);
    });
  });

  group('SubscriptionView', () {
    test('is active through the period\'s last day and renews the day after',
        () {
      final view = SubscriptionView.of('2027-02-14',
          today: DateTime.utc(2027, 2, 14),
          allowanceUsd: 1.08,
          storyCostUsd: 0.0072);
      expect(view.active, isTrue);
      expect(view.renewsOn, DateTime.utc(2027, 2, 15));
      expect(view.stories, 150);
      final after = SubscriptionView.of('2027-02-14',
          today: DateTime.utc(2027, 2, 15),
          allowanceUsd: 1.08,
          storyCostUsd: 0.0072);
      expect(after.active, isFalse);
      expect(
          SubscriptionView.of(null,
                  today: DateTime.utc(2027),
                  allowanceUsd: 1.08,
                  storyCostUsd: 0.0072)
              .active,
          isFalse);
    });
  });
}

/// A confirmation that rejects the tokens named in [rejections] and confirms the others.
final class FakeConfirmationByToken implements PurchaseConfirmation {
  FakeConfirmationByToken(this.rejections);

  final Map<String, String> rejections;

  @override
  Future<void> confirm(StoreKind store, String verification) async {
    if (rejections[verification] case final problem?) {
      throw PurchaseNotConfirmed(problem, rejected: true);
    }
  }
}
