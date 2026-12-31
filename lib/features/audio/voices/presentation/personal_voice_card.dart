// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnIcon, IconId, KIcons, PaperCard, PaperRow;
import 'package:material_ui/material_ui.dart';

import '../domain/personal_voice.dart';

/// The parent's Apple Personal Voice in the theater settings (iOS 17+; nothing where
/// [PersonalVoiceAccess.unsupported]):
/// - not asked yet: the row "Use my Personal Voice", which asks iOS once ([onRequest]);
/// - denied: how to allow it in the iOS Settings;
/// - allowed without a voice: "No Personal Voice on this device" and how to create one;
/// - allowed with a voice: a short note that it is listed under its language.
class PersonalVoiceCard extends StatelessWidget {
  const PersonalVoiceCard({
    super.key,
    required this.access,
    required this.hasVoice,
    required this.onRequest,
  });

  final PersonalVoiceAccess access;

  /// The device has at least one Personal Voice the app may use.
  final bool hasVoice;

  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (access) {
      PersonalVoiceAccess.unsupported => const SizedBox.shrink(),
      PersonalVoiceAccess.notDetermined => KeyedSubtree(
          key: const ValueKey('personalVoice'),
          child: PaperRow(
            key: const ValueKey('personalVoiceRequest'),
            icon: KIcons.speaks,
            title: l10n.personalVoiceUse,
            hint: l10n.personalVoiceUseHint,
            onTap: onRequest,
          ),
        ),
      PersonalVoiceAccess.denied => _Note(
          key: const ValueKey('personalVoiceDenied'),
          icon: KIcons.silent,
          title: l10n.personalVoiceDenied,
          text: l10n.personalVoiceDeniedHint,
        ),
      PersonalVoiceAccess.authorized when !hasVoice => _Note(
          key: const ValueKey('personalVoiceNone'),
          icon: KIcons.speaks,
          title: l10n.personalVoiceNone,
          text: l10n.personalVoiceNoneHint,
        ),
      PersonalVoiceAccess.authorized => _Note(
          key: const ValueKey('personalVoiceReady'),
          icon: KIcons.speaks,
          title: l10n.personalVoiceLabel,
          text: l10n.personalVoiceReady,
        ),
    };
  }
}

class _Note extends StatelessWidget {
  const _Note({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconId icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PaperCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DrawnIcon(icon, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(text),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
