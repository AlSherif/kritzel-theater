// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show
        ActionRank,
        ActionSpec,
        DrawnIcon,
        IconId,
        KIcons,
        KritzelButton,
        PaperCard,
        PaperDialog,
        WaitingMark,
        showPaperDialog;
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import 'settings_common.dart';

/// The connection to the family's own OpenRouter account: sign in, paste a key, the key's
/// label, limit and usage, disconnect.
class ConnectionCard extends ConsumerWidget {
  const ConnectionCard(this.state, {super.key});

  final AiConnectionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final notifier = ref.read(aiConnectionProvider.notifier);
    final language = Localizations.localeOf(context).toLanguageTag();

    Widget connectButtons({required bool again}) => Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            KritzelButton(
              key: const ValueKey('aiConnect'),
              label: again ? l10n.aiReconnect : l10n.aiConnect,
              icon: KIcons.signIn,
              onPressed: () => _connectByLogin(context, ref),
            ),
            KritzelButton(
              key: const ValueKey('aiPasteKey'),
              label: l10n.aiPasteKey,
              icon: KIcons.key,
              rank: ActionRank.secondary,
              onPressed: () => _pasteKey(context, ref),
            ),
          ],
        );

    final disconnect = KritzelButton(
      key: const ValueKey('aiDisconnect'),
      label: l10n.aiDisconnect,
      icon: KIcons.unlink,
      rank: ActionRank.secondary,
      onPressed: () => _disconnect(context, ref),
    );

    final (IconId icon, String title, List<Widget> body) = switch (state) {
      AiDisconnected() => (
          KIcons.cloudOff,
          l10n.aiNotConnected,
          [
            Text(l10n.aiConnectHint),
            const SizedBox(height: 16),
            connectButtons(again: false),
          ],
        ),
      AiWaitingForLogin() => (
          KIcons.waiting,
          l10n.aiWaiting,
          [
            Text(l10n.aiWaitingHint),
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: KritzelButton(
                key: const ValueKey('aiCancelLogin'),
                label: l10n.cancel,
                rank: ActionRank.secondary,
                onPressed: notifier.cancelLogin,
              ),
            ),
          ],
        ),
      AiConnected(:final info) => (
          KIcons.cloudDone,
          l10n.aiConnected,
          [
            if (info == null)
              Text(l10n.aiUnchecked)
            else ...[
              if (info.label case final label?)
                Text(l10n.aiKeyLabel(label), style: textTheme.titleMedium),
              Text(info.limitUsd == null
                  ? l10n.aiNoLimit
                  : l10n.aiLimit(formatUsd(info.limitUsd!, language))),
              Text(l10n.aiUsed(formatUsd(info.usageUsd, language))),
            ],
            const SizedBox(height: 16),
            Align(
                alignment: AlignmentDirectional.centerStart, child: disconnect),
          ],
        ),
      AiKeyRejected() => (
          KIcons.keyOff,
          l10n.aiKeyRejected,
          [
            connectButtons(again: true),
            const SizedBox(height: 12),
            Align(
                alignment: AlignmentDirectional.centerStart, child: disconnect),
          ],
        ),
    };

    return PaperCard(
      key: ValueKey('aiConnection-${state.runtimeType}'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              DrawnIcon(icon, size: 36),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: textTheme.headlineSmall)),
            ]),
            const SizedBox(height: 12),
            ...body,
          ],
        ),
      ),
    );
  }
}

/// The page the browser shows after the login, in the app's language.
String _callbackPage(AppLocalizations l10n, String language, bool success) {
  const escape = HtmlEscape();
  final text =
      escape.convert(success ? l10n.aiCallbackSuccess : l10n.aiCallbackFailed);
  final title = escape.convert(l10n.appTitle);
  return '<!DOCTYPE html><html lang="${escape.convert(language)}"><head>'
      '<meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<title>$title</title>'
      '<style>body{font-family:system-ui,sans-serif;font-size:1.4rem;'
      'text-align:center;padding:3rem 1.5rem}</style>'
      '</head><body><h1>$title</h1><p>$text</p></body></html>';
}

Future<void> _connectByLogin(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final language = Localizations.localeOf(context).languageCode;
  final failure = await ref
      .read(aiConnectionProvider.notifier)
      .connectByLogin((success) => _callbackPage(l10n, language, success));
  if (!context.mounted) return;
  if (failure != null) {
    showSettingsMessage(context, failureMessage(l10n, failure, language));
  } else {
    await askForConsentAfterConnecting(context, ref);
  }
}

Future<void> _pasteKey(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final failure = await showPaperDialog<Object?>(
    context,
    barrierDismissible: false,
    builder: (_) => const _PasteKeyDialog(),
  );
  if (!context.mounted) return;
  if (failure != null) {
    showSettingsMessage(
        context,
        failureMessage(
            l10n, failure, Localizations.localeOf(context).toLanguageTag()));
  } else {
    // Null also when the dialog was cancelled: then still not connected, no consent asked.
    await askForConsentAfterConnecting(context, ref);
  }
}

Future<void> _disconnect(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showPaperDialog<bool>(
    context,
    builder: (dialogContext) => PaperDialog(
      title: l10n.aiDisconnectQuestion,
      body: Text(l10n.aiDisconnectHint),
      actions: [
        ActionSpec(
          label: l10n.cancel,
          rank: ActionRank.secondary,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        ActionSpec(
          key: const ValueKey('aiDisconnectConfirm'),
          label: l10n.aiDisconnect,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    await ref.read(aiConnectionProvider.notifier).disconnect();
  }
}

/// Asks for a key, checks and stores it; pops with the failure, or null.
class _PasteKeyDialog extends ConsumerStatefulWidget {
  const _PasteKeyDialog();

  @override
  ConsumerState<_PasteKeyDialog> createState() => _PasteKeyDialogState();
}

class _PasteKeyDialogState extends ConsumerState<_PasteKeyDialog> {
  final _field = TextEditingController();
  var _checking = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_checking || _field.text.trim().isEmpty) return;
    setState(() => _checking = true);
    final failure =
        await ref.read(aiConnectionProvider.notifier).pasteKey(_field.text);
    if (mounted) Navigator.of(context).pop(failure);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dialog = PaperDialog(
      title: l10n.aiPasteKeyTitle,
      body: _checking
          ? Row(children: [
              const WaitingMark(),
              const SizedBox(width: 16),
              Expanded(child: Text(l10n.aiChecking)),
            ])
          : TextField(
              key: const ValueKey('aiPasteKeyField'),
              controller: _field,
              autofocus: true,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(hintText: l10n.aiPasteKeyHint),
              onSubmitted: (_) => _submit(),
            ),
      actions: [
        ActionSpec(
          label: l10n.cancel,
          rank: ActionRank.secondary,
          onPressed: _checking ? null : () => Navigator.of(context).pop(),
        ),
        ActionSpec(
          key: const ValueKey('aiPasteKeyConfirm'),
          label: l10n.aiPasteKeyConfirm,
          onPressed: _checking ? null : _submit,
        ),
      ],
    );
    return PopScope(canPop: !_checking, child: dialog);
  }
}
