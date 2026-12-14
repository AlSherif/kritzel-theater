// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:url_launcher/url_launcher.dart';

/// The in-app browser for the OpenRouter login: SFSafariViewController on iOS, Custom Tabs on
/// Android (ADR-0016 item 3).
final class InAppBrowser {
  const InAppBrowser();

  /// Opens [url]; false when no browser could show it.
  Future<bool> open(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.inAppBrowserView);
    } on Object {
      return false;
    }
  }

  /// Closes the in-app browser where the platform supports it (iOS; Android only for web views).
  Future<void> close() async {
    try {
      if (await supportsCloseForLaunchMode(LaunchMode.inAppBrowserView)) {
        await closeInAppWebView();
      }
    } on Object {
      // Nothing to close, or the platform can't: the parent closes it.
    }
  }
}
