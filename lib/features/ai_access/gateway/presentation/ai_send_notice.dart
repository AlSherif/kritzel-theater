// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/ai_request.dart';
import '../domain/ai_result.dart';
import 'ai_providers.dart';

/// The notice's cost line for [estimate] (owner, 2026-12-15): "less than 1 cent" when the upper
/// bound is below 0.01 USD; otherwise both bounds in whole cents ("about 0.02 to 0.05 USD"), one
/// value when they round equal. A lower bound that rounds to nothing shows as 1 cent.
String costLine(AppLocalizations l10n, CostEstimate estimate, String language) {
  if (estimate.maxUsd < 0.01) return l10n.aiSendNoticeCostUnderCent;
  final maxCents = (estimate.maxUsd * 100).round();
  final minCents =
      math.min(math.max((estimate.minUsd * 100).round(), 1), maxCents);
  final format =
      NumberFormat.decimalPatternDigits(locale: language, decimalDigits: 2);
  String amount(int cents) => format.format(cents / 100);
  return minCents == maxCents
      ? l10n.aiSendNoticeCostAbout(amount(maxCents))
      : l10n.aiSendNoticeCost(amount(minCents), amount(maxCents));
}

/// The small notice next to a consumer's send button (FIRST_DRAFT Q7: "a small notice on each
/// scan"): what [request] sends to OpenRouter and its estimated cost, or that the cost can't be
/// estimated (offline, not connected, or no consent yet: then nothing is fetched).
///
/// [AiSendNotice.estimated] is for a consumer that sends several requests, or builds its requests
/// behind its own port: it names the number of [pictures] and estimates the cost with
/// [estimate] (null: can't be estimated), called again when the consent or [estimateKey]
/// changes.
class AiSendNotice extends ConsumerStatefulWidget {
  const AiSendNotice(AiRequest this.request, {super.key})
      : pictures = null,
        estimate = null,
        estimateKey = null;

  /// The notice for requests carrying [pictures] pictures in all, costing what [estimate]
  /// says (plan ai-scan: one request per photo of a scan session).
  const AiSendNotice.estimated(
      {super.key,
      required int this.pictures,
      required Future<CostEstimate?> Function() this.estimate,
      this.estimateKey})
      : request = null;

  final AiRequest? request;
  final int? pictures;
  final Future<CostEstimate?> Function()? estimate;

  /// What [estimate] depends on besides [pictures]; a change estimates again.
  final Object? estimateKey;

  @override
  ConsumerState<AiSendNotice> createState() => _AiSendNoticeState();
}

/// What the estimate depends on: equal for requests a consumer rebuilds with the same content,
/// so a rebuild doesn't fetch the prices again.
typedef _RequestShape = (
  AiModelSlot,
  int instructions,
  int texts,
  int images,
  int imageBytes,
  int maxOutputTokens
);

_RequestShape _shapeOf(AiRequest request) {
  var texts = 0, images = 0, imageBytes = 0;
  for (final part in request.parts) {
    switch (part) {
      case AiText(:final text):
        texts += text.length;
      case AiImage(:final bytes):
        images++;
        imageBytes += bytes.length;
    }
  }
  return (
    request.slot,
    request.instructions.length,
    texts,
    images,
    imageBytes,
    request.maxOutputTokens
  );
}

class _AiSendNoticeState extends ConsumerState<AiSendNotice> {
  Future<CostEstimate?>? _estimate;
  Object? _estimated;
  Object? _consent;

  /// The last cost text, kept while a new estimate loads (no flicker).
  String? _lastCost;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).toLanguageTag();
    // A new estimate when the request or the consent changes (none is fetched without it).
    final consent = ref.watch(aiConsentProvider).value;
    final request = widget.request;
    final Object shape = request == null
        ? (widget.pictures, widget.estimateKey)
        : _shapeOf(request);
    if (_estimate == null || _estimated != shape || _consent != consent) {
      _estimated = shape;
      _consent = consent;
      _estimate = request == null
          ? widget.estimate!()
          : ref.read(aiGatewayProvider).estimate(request);
    }
    final pictures =
        widget.pictures ?? request!.parts.whereType<AiImage>().length;
    final what = pictures == 0
        ? l10n.aiSendNoticeText
        : l10n.aiSendNoticePictures(pictures);
    return FutureBuilder<CostEstimate?>(
      future: _estimate,
      builder: (context, snapshot) {
        final done = snapshot.connectionState == ConnectionState.done;
        final estimate = snapshot.data;
        final cost = !done
            ? _lastCost
            : _lastCost = estimate == null
                ? l10n.aiSendNoticeCostUnknown
                : costLine(l10n, estimate, language);
        return Semantics(
          container: true,
          child: Row(
            key: const ValueKey('aiSendNotice'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const DrawnIcon(KIcons.send, size: 24),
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
