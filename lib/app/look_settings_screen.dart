// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_localizations.dart';
import '../features/themes/themes.dart' show LookSettingsSection, ParentPage;

/// Settings → Look (plan look-setting): `themes`' [LookSettingsSection] on a screen of the
/// settings hub, behind its parent gate. What follows a changed look (the offer of the
/// matching story audience) is the hub's, once this screen is left.
class LookSettingsScreen extends StatelessWidget {
  const LookSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ParentPage(
      title: l10n.settingsLook,
      screenId: 'lookSettings',
      child: const LookSettingsSection(),
    );
  }
}
