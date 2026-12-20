// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// Tells the family that a delete stopped because who uses the thing couldn't be found out
/// (review D6: nothing is deleted without knowing its users).
void showUsageUnknown(BuildContext context) =>
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        key: const ValueKey('usageUnknown'),
        content: Text(AppLocalizations.of(context).usageUnknown)));
