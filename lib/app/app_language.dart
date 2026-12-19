// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's language (owner, 2026-12-18): like the device (default), German or English. The
/// shell owns it (architecture §5, "app settings (language)"); `MaterialApp.locale` follows it, so
/// the UI, the sample show, new AI texts and the voice settings' language order change at once.
enum AppLanguage {
  device(null),
  de(Locale('de')),
  en(Locale('en'));

  const AppLanguage(this.locale);

  /// The locale the app uses; null = the device's.
  final Locale? locale;
}

/// Where the choice is kept on this device (`shared_preferences`, key `app.language`). Reads
/// never fail (a missing or unknown value is [AppLanguage.device]); writes throw when the store
/// is unavailable.
class AppLanguageStore {
  AppLanguageStore([Future<SharedPreferences> Function()? store])
      : _store = store ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _store;

  static const _key = 'app.language';

  Future<AppLanguage> read() async {
    try {
      final name = (await _store()).getString(_key);
      return AppLanguage.values
          .firstWhere((l) => l.name == name, orElse: () => AppLanguage.device);
    } on Object {
      return AppLanguage.device;
    }
  }

  Future<void> write(AppLanguage language) async {
    final store = await _store();
    if (language == AppLanguage.device) {
      await store.remove(_key);
    } else {
      await store.setString(_key, language.name);
    }
  }
}

/// The store the language is kept in (tests override it).
final appLanguageStoreProvider =
    Provider<AppLanguageStore>((ref) => AppLanguageStore());

/// The language read before the app starts (`main` overrides it, so the first frame already
/// speaks the family's language).
final initialAppLanguageProvider =
    Provider<AppLanguage>((ref) => AppLanguage.device);

/// The app's language now; [AppLanguageNotifier.choose] changes and saves it.
class AppLanguageNotifier extends Notifier<AppLanguage> {
  @override
  AppLanguage build() => ref.watch(initialAppLanguageProvider);

  /// Switches the app to [language] at once and saves the choice.
  Future<void> choose(AppLanguage language) async {
    state = language;
    await ref.read(appLanguageStoreProvider).write(language);
  }
}

final appLanguageProvider =
    NotifierProvider<AppLanguageNotifier, AppLanguage>(AppLanguageNotifier.new);
