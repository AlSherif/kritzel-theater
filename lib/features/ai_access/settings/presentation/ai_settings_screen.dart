// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/search_field.dart';
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import 'audience_card.dart';
import 'fine_words_card.dart';
import 'free_models.dart';

/// The OpenRouter models offered for any slot (tests override it).
final aiModelsProvider = FutureProvider.autoDispose<List<AiModelInfo>>(
    (ref) => ref.watch(aiProviderProvider).models());

/// The model of a slot: the one in use, the default and the recommended ones (best first).
typedef SlotModel = ({
  String model,
  String defaultModel,
  List<String> recommended,
});

/// The model in use per slot (the parent's choice or the default).
final aiSlotModelProvider = FutureProvider.autoDispose
    .family<SlotModel, AiModelSlot>((ref, slot) async {
  final settings = ref.watch(modelSettingsProvider);
  final defaultModel = await settings.defaultFor(slot);
  return (
    model: await settings.chosenFor(slot) ?? defaultModel,
    defaultModel: defaultModel,
    recommended: await settings.recommendedFor(slot),
  );
});

/// The grown-ups' AI settings ("AI (OpenRouter)", behind the parent gate of the settings hub;
/// ADR-0016): connect by signing in on OpenRouter or by pasting a key (the consent follows right
/// after), see the key's label, limit and usage, give or withdraw the consent, switch the cost
/// gate on with its daily limit, choose who the stories are for ([AudienceCard]), choose the
/// model per slot with its price, disconnect.
class AiSettingsScreen extends ConsumerWidget {
  const AiSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final connection = ref.watch(aiConnectionProvider);
    final managed = ref.watch(managedAiAccessProvider);
    final way = ref.watch(aiWayProvider).value;
    final managedWay = managed != null && way == managed.providerId;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAi)),
      body: SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('aiSettingsList'),
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(managed == null ? l10n.aiIntro : l10n.aiIntroManaged,
                      style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 24),
                  if (managed != null) ...[
                    _WayCard(managed: managed, way: way),
                    const SizedBox(height: 16),
                  ],
                  if (managedWay)
                    managed.settingsSection()
                  else if (managed == null || way != null)
                    switch (connection) {
                      AsyncData(:final value) => _ConnectionCard(value),
                      AsyncError() => const _ConnectionCard(AiDisconnected()),
                      _ => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                    },
                  const SizedBox(height: 16),
                  const _ConsentCard(),
                  const SizedBox(height: 16),
                  const _CostGateCard(),
                  const SizedBox(height: 16),
                  const AudienceCard(),
                  const SizedBox(height: 16),
                  const FineWordsCard(),
                  if (connection.value is AiConnected) ...[
                    const SizedBox(height: 32),
                    Text(l10n.aiModels,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    for (final slot in AiModelSlot.values) _SlotTile(slot),
                    const SizedBox(height: 8),
                    const FreeModelsSwitch(),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The size of the screen's buttons: big enough for a quick tap.
final _bigButton = FilledButton.styleFrom(
  minimumSize: const Size(240, 64),
  padding: const EdgeInsets.symmetric(horizontal: 24),
);

final _bigOutlined = OutlinedButton.styleFrom(
  minimumSize: const Size(240, 64),
  padding: const EdgeInsets.symmetric(horizontal: 24),
);

/// "How the app reaches the AI" (store builds with Kritzel AI, plan kritzel-ai-provider): Kritzel
/// AI ("No account needed. Run by the Kritzel-Theater project with OpenRouter.") or the family's
/// own OpenRouter account. Each way keeps its own key and consent.
class _WayCard extends ConsumerWidget {
  const _WayCard({required this.managed, required this.way});

  final ManagedAiAccess managed;
  final String? way;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final way = this.way;
    return Card(
      key: const ValueKey('aiWay'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.alt_route, size: 36),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(l10n.aiWayTitle, style: textTheme.headlineSmall)),
            ]),
            const SizedBox(height: 8),
            if (way == null)
              const LinearProgressIndicator()
            else
              RadioGroup<String>(
                groupValue: way,
                onChanged: (id) {
                  if (id == null || id == way) return;
                  ref.read(aiWayProvider.notifier).choose(id);
                },
                child: Column(children: [
                  RadioListTile<String>(
                    key: ValueKey('aiWay-${managed.providerId}'),
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 72,
                    value: managed.providerId,
                    title: Text(l10n.aiWayKritzel),
                    subtitle: Text(l10n.aiWayKritzelHint),
                  ),
                  RadioListTile<String>(
                    key: const ValueKey('aiWay-$openRouterOwnId'),
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 72,
                    value: openRouterOwnId,
                    title: Text(l10n.aiWayOwn),
                    subtitle: Text(l10n.aiWayOwnHint),
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}

class _ConnectionCard extends ConsumerWidget {
  const _ConnectionCard(this.state);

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
            FilledButton.icon(
              key: const ValueKey('aiConnect'),
              style: _bigButton,
              onPressed: () => _connectByLogin(context, ref),
              icon: const Icon(Icons.login),
              label: Text(again ? l10n.aiReconnect : l10n.aiConnect),
            ),
            OutlinedButton.icon(
              key: const ValueKey('aiPasteKey'),
              style: _bigOutlined,
              onPressed: () => _pasteKey(context, ref),
              icon: const Icon(Icons.key),
              label: Text(l10n.aiPasteKey),
            ),
          ],
        );

    final disconnect = OutlinedButton.icon(
      key: const ValueKey('aiDisconnect'),
      style: _bigOutlined,
      onPressed: () => _disconnect(context, ref),
      icon: const Icon(Icons.link_off),
      label: Text(l10n.aiDisconnect),
    );

    final (IconData icon, String title, List<Widget> body) = switch (state) {
      AiDisconnected() => (
          Icons.cloud_off,
          l10n.aiNotConnected,
          [
            Text(l10n.aiConnectHint),
            const SizedBox(height: 16),
            connectButtons(again: false),
          ],
        ),
      AiWaitingForLogin() => (
          Icons.hourglass_top,
          l10n.aiWaiting,
          [
            Text(l10n.aiWaitingHint),
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                key: const ValueKey('aiCancelLogin'),
                style: _bigOutlined,
                onPressed: notifier.cancelLogin,
                child: Text(l10n.cancel),
              ),
            ),
          ],
        ),
      AiConnected(:final info) => (
          Icons.cloud_done,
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
          Icons.key_off,
          l10n.aiKeyRejected,
          [
            connectButtons(again: true),
            const SizedBox(height: 12),
            Align(
                alignment: AlignmentDirectional.centerStart, child: disconnect),
          ],
        ),
    };

    return Card(
      key: ValueKey('aiConnection-${state.runtimeType}'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(icon, size: 36),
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

/// The parent's consent: given on a date, or not; give it (the consent dialog) or withdraw it.
class _ConsentCard extends ConsumerWidget {
  const _ConsentCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final consent = ref.watch(aiConsentProvider);
    final given = consent.value;
    return Card(
      key: ValueKey(given == null ? 'aiConsent-none' : 'aiConsent-given'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(given == null ? Icons.shield_outlined : Icons.verified_user,
                  size: 36),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(l10n.aiConsentHeading,
                      style: textTheme.headlineSmall)),
            ]),
            const SizedBox(height: 12),
            if (consent.isLoading)
              const LinearProgressIndicator()
            else ...[
              Text(given == null
                  ? l10n.aiConsentNotGiven
                  : l10n.aiConsentGiven(given.givenAt.toLocal())),
              const SizedBox(height: 16),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: given == null
                    ? FilledButton.icon(
                        key: const ValueKey('aiConsentGive'),
                        style: _bigButton,
                        onPressed: () => askForAiConsent(context),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: Text(l10n.aiConsentGive),
                      )
                    : OutlinedButton.icon(
                        key: const ValueKey('aiConsentWithdraw'),
                        style: _bigOutlined,
                        onPressed: () =>
                            ref.read(aiConsentProvider.notifier).withdraw(),
                        icon: const Icon(Icons.undo),
                        label: Text(l10n.aiConsentWithdrawButton),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// What today's paid requests cost so far (for the cost gate's card).
final aiSpentTodayProvider = FutureProvider.autoDispose<double>(
    (ref) => ref.watch(costGateStoreProvider).spentToday());

/// The cost gate (owner, 2026-12-17): "Ask a parent before paid requests", off by default; when
/// on, the daily limit in USD and what today's paid requests cost so far.
class _CostGateCard extends ConsumerStatefulWidget {
  const _CostGateCard();

  @override
  ConsumerState<_CostGateCard> createState() => _CostGateCardState();
}

class _CostGateCardState extends ConsumerState<_CostGateCard> {
  final _limit = TextEditingController();

  /// Why the typed limit isn't used (null: it is).
  String? Function(AppLocalizations)? _error;
  double? _shown;

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  /// [text] as an amount in USD (a comma or a point before the cents); null unless above 0.
  static double? _amountOf(String text) {
    final value = double.tryParse(text.trim().replaceAll(',', '.'));
    return value != null && value.isFinite && value > 0 ? value : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final language = Localizations.localeOf(context).toLanguageTag();
    final gate = ref.watch(aiCostGateProvider).value;
    if (gate != null && gate.dailyLimitUsd != _shown) {
      // The stored limit, unless the field already says it (no jump while typing).
      if (_amountOf(_limit.text) != gate.dailyLimitUsd) {
        _limit.text = usdAmount(gate.dailyLimitUsd, language);
      }
      _shown = gate.dailyLimitUsd;
    }
    final spent = ref.watch(aiSpentTodayProvider).value;
    return Card(
      key: const ValueKey('aiCostGate'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.savings_outlined, size: 36),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(l10n.aiCostGateHeading,
                      style: textTheme.headlineSmall)),
            ]),
            const SizedBox(height: 8),
            if (gate == null)
              const LinearProgressIndicator()
            else ...[
              SwitchListTile(
                key: const ValueKey('aiCostGateSwitch'),
                contentPadding: EdgeInsets.zero,
                value: gate.enabled,
                onChanged: (on) =>
                    ref.read(aiCostGateProvider.notifier).setEnabled(on),
                title: Text(l10n.aiCostGateSwitch),
                subtitle: Text(l10n.aiCostGateHint),
              ),
              if (gate.enabled) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: TextField(
                      key: const ValueKey('aiCostGateLimit'),
                      controller: _limit,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: l10n.aiCostGateLimit,
                        errorText: _error?.call(l10n),
                        errorMaxLines: 3,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (text) {
                        final typed = _amountOf(text);
                        // At least one cent (plan exploration-fixes, U19).
                        final amount =
                            typed != null && typed >= CostGate.minLimitUsd
                                ? typed
                                : null;
                        setState(() => _error = typed == null
                            ? (l) => l.aiCostGateLimitInvalid
                            : amount == null
                                ? (l) => l.aiCostGateLimitTooSmall
                                : null);
                        if (amount != null) {
                          _shown = amount;
                          ref
                              .read(aiCostGateProvider.notifier)
                              .setLimit(amount);
                        }
                      },
                    ),
                  ),
                ),
                if (spent != null) ...[
                  const SizedBox(height: 12),
                  Text(l10n.aiCostGateSpentToday(usdAmount(spent, language)),
                      key: const ValueKey('aiCostGateSpent')),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Right after connecting: the consent, unless the current one is stored already.
Future<void> _askForConsentAfterConnecting(
    BuildContext context, WidgetRef ref) async {
  if (ref.read(aiConnectionProvider).value is! AiConnected) return;
  if (await ref.read(consentStoreProvider).hasCurrentConsent()) return;
  if (context.mounted) await askForAiConsent(context);
}

/// [amount] in USD for [language]: two decimals, more for small amounts (prices per picture).
String formatUsd(double amount, String language) {
  final digits = amount <= 0
      ? 2
      : (1 - (math.log(amount) / math.ln10).floor()).clamp(2, 6);
  return NumberFormat.currency(
          locale: language, name: 'USD', symbol: 'USD', decimalDigits: digits)
      .format(amount);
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

/// The message for a failed connect, paste or login ([language] for a daily limit's reset time).
String failureMessage(AppLocalizations l10n, Object failure,
        [String language = 'en']) =>
    switch (failure) {
      AiInvalidKey() || AiNotConnected() => l10n.aiErrorInvalidKey,
      AiNoCredit() => l10n.aiErrorNoCredit,
      AiRateLimited() => rateLimitMessage(l10n, failure, language),
      AiOffline() => l10n.aiErrorOffline,
      AiProviderUnavailable() => l10n.aiErrorProvider,
      LoginFailure(reason: LoginError.cancelled) => l10n.aiLoginCancelled,
      LoginFailure(reason: LoginError.timedOut) => l10n.aiLoginTimedOut,
      LoginFailure(reason: LoginError.denied) => l10n.aiLoginDenied,
      LoginFailure(reason: LoginError.noBrowser) => l10n.aiNoBrowser,
      LoginFailure() => l10n.aiLoginFailed,
      _ => l10n.aiErrorOther,
    };

void _show(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<void> _connectByLogin(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final language = Localizations.localeOf(context).languageCode;
  final failure = await ref
      .read(aiConnectionProvider.notifier)
      .connectByLogin((success) => _callbackPage(l10n, language, success));
  if (!context.mounted) return;
  if (failure != null) {
    _show(context, failureMessage(l10n, failure, language));
  } else {
    await _askForConsentAfterConnecting(context, ref);
  }
}

Future<void> _pasteKey(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final failure = await showDialog<Object?>(
    context: context,
    // While the key is checked the dialog stays, so its result is shown.
    barrierDismissible: false,
    builder: (_) => const _PasteKeyDialog(),
  );
  if (!context.mounted) return;
  if (failure != null) {
    _show(
        context,
        failureMessage(
            l10n, failure, Localizations.localeOf(context).toLanguageTag()));
  } else {
    // Null also when the dialog was cancelled: then still not connected, no consent asked.
    await _askForConsentAfterConnecting(context, ref);
  }
}

Future<void> _disconnect(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.aiDisconnectQuestion),
      content: Text(l10n.aiDisconnectHint),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('aiDisconnectConfirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.aiDisconnect),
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
    final dialog = AlertDialog(
      title: Text(l10n.aiPasteKeyTitle),
      content: _checking
          ? Row(children: [
              const CircularProgressIndicator(),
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
        TextButton(
          onPressed: _checking ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('aiPasteKeyConfirm'),
          onPressed: _checking ? null : _submit,
          child: Text(l10n.aiPasteKeyConfirm),
        ),
      ],
    );
    return PopScope(canPop: !_checking, child: dialog);
  }
}

/// The price of a typical picture request with [model], when its prices are known.
/// The price of a typical picture request with [model] ("about USD 0.0015 per picture"), or
/// "free, with a daily limit" for a model without any price (OpenRouter's free models).
/// The price of [slot]'s typical request with [model]: per picture, per story.
String _typicalPrice(AppLocalizations l10n, AiModelInfo model, String language,
    AiModelSlot slot) {
  final price = estimateCost(typicalRequestOf(slot), model).maxUsd;
  if (price == 0) return l10n.aiPriceFree;
  final amount = formatUsd(price, language);
  return switch (slot) {
    AiModelSlot.vision => l10n.aiPricePerPicture(amount),
    AiModelSlot.story => l10n.aiPricePerStory(amount),
  };
}

String _slotTitle(AppLocalizations l10n, AiModelSlot slot) => switch (slot) {
      AiModelSlot.vision => l10n.aiSlotVision,
      AiModelSlot.story => l10n.aiSlotStory,
    };

String _slotHint(AppLocalizations l10n, AiModelSlot slot) => switch (slot) {
      AiModelSlot.vision => l10n.aiSlotVisionHint,
      AiModelSlot.story => l10n.aiSlotStoryHint,
    };

/// One slot: its model, the default mark, the price per picture, and "Choose a model".
class _SlotTile extends ConsumerWidget {
  const _SlotTile(this.slot);

  final AiModelSlot slot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    final textTheme = Theme.of(context).textTheme;
    final current = ref.watch(aiSlotModelProvider(slot)).value;
    final models = ref.watch(aiModelsProvider);
    final info = switch ((current, models.value)) {
      (final current?, final list?) =>
        list.where((model) => model.id == current.model).firstOrNull,
      _ => null,
    };
    return Card(
      key: ValueKey('aiSlot-${slot.name}'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_slotTitle(l10n, slot), style: textTheme.titleLarge),
            Text(_slotHint(l10n, slot)),
            const SizedBox(height: 12),
            if (current == null)
              const LinearProgressIndicator()
            else ...[
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(info?.name ?? current.model,
                      key: ValueKey('aiSlotModel-${slot.name}'),
                      style: textTheme.titleMedium),
                  if (current.model == current.defaultModel)
                    Chip(label: Text(l10n.aiModelDefault)),
                ],
              ),
              if (info != null)
                Text(_typicalPrice(l10n, info, language, slot))
              else if (models.hasError)
                Text(l10n.aiModelsOffline),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: ValueKey('aiChooseModel-${slot.name}'),
                style: _bigOutlined,
                onPressed: current == null
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => _ModelPicker(slot))),
                icon: const Icon(Icons.tune),
                label: Text(l10n.aiChooseModel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The recommended models first, in [recommended]'s order, then the others cheapest first.
int Function(AiModelInfo, AiModelInfo) _byRecommendation(
        List<String> recommended, AiModelSlot slot) =>
    (a, b) {
      int rank(AiModelInfo model) {
        final index = recommended.indexOf(model.id);
        return index < 0 ? recommended.length : index;
      }

      final byRank = rank(a).compareTo(rank(b));
      if (byRank != 0) return byRank;
      final typical = typicalRequestOf(slot);
      return estimateCost(typical, a)
          .maxUsd
          .compareTo(estimateCost(typical, b).maxUsd);
    };

/// The mark of [model] in the picker: "Default", else "Recommended", else none.
Widget? _marks(AppLocalizations l10n, String model, SlotModel? current) =>
    model == current?.defaultModel
        ? Chip(label: Text(l10n.aiModelDefault))
        : (current?.recommended.contains(model) ?? false)
            ? Chip(label: Text(l10n.aiModelRecommended))
            : null;

/// The models that fit [slot], searchable: the measured ones from `models.json` (recommended
/// first, in their order; the default and the recommended ones marked), then, with the switch
/// on, the unmeasured free ones under a warning (plan provider-port).
class _ModelPicker extends ConsumerStatefulWidget {
  const _ModelPicker(this.slot);

  final AiModelSlot slot;

  @override
  ConsumerState<_ModelPicker> createState() => _ModelPickerState();
}

class _ModelPickerState extends ConsumerState<_ModelPicker> {
  var _query = '';

  Future<void> _choose(String model) async {
    await ref.read(modelSettingsProvider).choose(widget.slot, model);
    // The parent may have gone back while the choice was saved.
    if (!mounted) return;
    ref.invalidate(aiSlotModelProvider(widget.slot));
    await Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    final current = ref.watch(aiSlotModelProvider(widget.slot)).value;
    final models = ref.watch(aiModelsProvider);
    final allowsFree = ref.watch(aiAllowsFreeModelsProvider);
    final showFree = ref.watch(aiShowUnmeasuredFreeProvider);
    final query = _query.trim().toLowerCase();
    bool matches(AiModelInfo model) =>
        query.isEmpty ||
        model.id.toLowerCase().contains(query) ||
        model.name.toLowerCase().contains(query);
    Widget tile(AiModelInfo model, {bool unmeasured = false}) {
      final chosen = model.id == current?.model;
      return ListTile(
        key: ValueKey('aiModel-${model.id}'),
        minTileHeight: 72,
        selected: chosen,
        leading: Icon(
            chosen ? Icons.radio_button_checked : Icons.radio_button_unchecked),
        title: Text(model.name),
        subtitle: Text(
            '${model.id}\n${_typicalPrice(l10n, model, language, widget.slot)}'),
        isThreeLine: true,
        trailing: unmeasured
            ? Chip(label: Text(l10n.aiModelUnmeasured))
            : _marks(l10n, model.id, current),
        onTap: () => _choose(model.id),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aiChooseModel)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SearchField(
                    key: const ValueKey('aiModelSearch'),
                    hintText: l10n.aiSearchModels,
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
                Expanded(
                  child: switch ((models, allowsFree, showFree)) {
                    (
                      AsyncData(value: final list),
                      AsyncData(value: final allows),
                      AsyncData(value: final show),
                    ) =>
                      () {
                        final listed = {
                          if (current != null) ...[
                            current.model,
                            current.defaultModel,
                            ...current.recommended,
                          ],
                        };
                        final picked = pickerModels(list,
                            slot: widget.slot,
                            listed: listed,
                            showUnmeasuredFree: show,
                            allowsFreeModels: allows,
                            inUse: current?.model);
                        final order = _byRecommendation(
                            current?.recommended ?? const [], widget.slot);
                        final measured = picked.measured.where(matches).toList()
                          ..sort(order);
                        final unmeasured = picked.unmeasured
                            .where(matches)
                            .toList()
                          ..sort(order);
                        if (measured.isEmpty && unmeasured.isEmpty) {
                          return Center(child: Text(l10n.aiNoModels));
                        }
                        final rows = [
                          for (final model in measured) tile(model),
                          if (unmeasured.isNotEmpty)
                            const UnmeasuredWarning(
                                key: ValueKey('aiUnmeasuredWarning')),
                          for (final model in unmeasured)
                            tile(model, unmeasured: true),
                        ];
                        return ListView.builder(
                          key: const ValueKey('aiModelList'),
                          itemCount: rows.length,
                          itemBuilder: (context, index) => rows[index],
                        );
                      }(),
                    (AsyncError(), _, _) => Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(l10n.aiModelsOffline,
                            key: const ValueKey('aiModelsOffline')),
                      ),
                    _ => const Center(child: CircularProgressIndicator()),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
