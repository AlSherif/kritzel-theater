// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:url_launcher/url_launcher.dart';

/// Opens a mail draft in the device's mail app ("Report this", plan language-check): nothing is
/// sent until the family sends it there.
class MailDrafts {
  const MailDrafts();

  /// Opens [mailto]; false when no app could take it.
  Future<bool> open(Uri mailto) async {
    try {
      return await launchUrl(mailto, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
