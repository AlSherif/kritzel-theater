// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnIcon, KIcons, PaperCard;
import 'package:material_ui/material_ui.dart';

import '../../gateway/gateway.dart';
import '../../safety/safety.dart';

/// The label and the one sentence on whom it is for of a known [audience] (plan
/// audience-setting, Decision 9; plan privacy-and-store-texts reuses them).
(String label, String hint) audienceTexts(
        AppLocalizations l10n, AiAudience audience) =>
    switch (audience) {
      AiAudience.little => (l10n.audienceLittle, l10n.audienceLittleHint),
      AiAudience.teen => (l10n.audienceTeen, l10n.audienceTeenHint),
      AiAudience.adult => (l10n.audienceAdult, l10n.audienceAdultHint),
      _ => (l10n.audienceChild, l10n.audienceChildHint),
    };

/// "Who are the stories for?" (behind the settings hub's parent gate, like the whole AI
/// settings): four choices that carry the looks' names (ADR-0039), from the little ones over
/// kids (the default) and big kids and teens to grown-ups, each with one sentence on whom it is
/// for, and the parent's optional extra rules, added after the fixed
/// rules. Every change is stored at once; the gateway reads it for the next request.
class AudienceCard extends ConsumerStatefulWidget {
  const AudienceCard({super.key});

  @override
  ConsumerState<AudienceCard> createState() => _AudienceCardState();
}

class _AudienceCardState extends ConsumerState<AudienceCard> {
  final _extra = TextEditingController();
  var _filled = false;

  @override
  void dispose() {
    _extra.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final rules = ref.watch(currentAudienceProvider).value;
    if (rules != null && !_filled) {
      // The stored text once; afterwards the field is the parent's (no jump while typing).
      _extra.text = rules.extraRules ?? '';
      _filled = true;
    }
    return PaperCard(
      key: const ValueKey('aiAudience'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const DrawnIcon(KIcons.audience, size: 36),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(l10n.aiAudienceHeading,
                      style: textTheme.headlineSmall)),
            ]),
            const SizedBox(height: 8),
            Text(l10n.aiAudienceIntro, style: textTheme.bodyMedium),
            const SizedBox(height: 8),
            if (rules == null)
              const LinearProgressIndicator()
            else ...[
              RadioGroup<String>(
                groupValue: rules.audience.id,
                onChanged: (id) {
                  if (id == null) return;
                  ref
                      .read(currentAudienceProvider.notifier)
                      .setAudience(AiAudience(id));
                },
                child: Column(children: [
                  for (final audience in AiAudience.known)
                    RadioListTile<String>(
                      key: ValueKey('aiAudience-${audience.id}'),
                      contentPadding: EdgeInsets.zero,
                      minTileHeight: 72,
                      value: audience.id,
                      title: Text(audienceTexts(l10n, audience).$1),
                      subtitle: Text(audienceTexts(l10n, audience).$2),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('aiExtraRules'),
                controller: _extra,
                minLines: 2,
                maxLines: 6,
                maxLength: AudienceRules.maxExtraRulesLength,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.aiExtraRules,
                  helperText: l10n.aiExtraRulesHint,
                  helperMaxLines: 4,
                  border: const OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                onChanged: (text) => ref
                    .read(currentAudienceProvider.notifier)
                    .setExtraRules(text),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
