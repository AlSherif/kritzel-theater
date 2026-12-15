// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/ai_request.dart';
import '../domain/ai_result.dart';
import 'ai_providers.dart';
import 'ai_settings_screen.dart' show formatUsd;

/// The small notice next to a consumer's send button (FIRST_DRAFT Q7: "a small notice on each
/// scan"): what [request] sends to OpenRouter and its estimated cost, or that the cost can't be
/// estimated (offline, not connected, or no consent yet: then nothing is fetched).
class AiSendNotice extends ConsumerStatefulWidget {
  const AiSendNotice(this.request, {super.key});

  final AiRequest request;

  @override
  ConsumerState<AiSendNotice> createState() => _AiSendNoticeState();
}

class _AiSendNoticeState extends ConsumerState<AiSendNotice> {
  Future<CostEstimate?>? _estimate;
  AiRequest? _estimated;
  Object? _consent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    // A new estimate when the request or the consent changes (none is fetched without it).
    final consent = ref.watch(aiConsentProvider).value;
    if (_estimate == null ||
        !identical(_estimated, widget.request) ||
        _consent != consent) {
      _estimated = widget.request;
      _consent = consent;
      _estimate = ref.read(aiGatewayProvider).estimate(widget.request);
    }
    final pictures = widget.request.parts.whereType<AiImage>().length;
    final what = pictures == 0
        ? l10n.aiSendNoticeText
        : l10n.aiSendNoticePictures(pictures);
    return FutureBuilder<CostEstimate?>(
      future: _estimate,
      builder: (context, snapshot) {
        final done = snapshot.connectionState == ConnectionState.done;
        final estimate = snapshot.data;
        final cost = !done
            ? null
            : estimate == null
                ? l10n.aiSendNoticeCostUnknown
                : l10n.aiSendNoticeCost(formatUsd(estimate.minUsd, language),
                    formatUsd(estimate.maxUsd, language));
        return Semantics(
          container: true,
          child: Row(
            key: const ValueKey('aiSendNotice'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.cloud_upload_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(cost == null ? what : '$what $cost',
                    key: const ValueKey('aiSendNoticeText')),
              ),
            ],
          ),
        );
      },
    );
  }
}
