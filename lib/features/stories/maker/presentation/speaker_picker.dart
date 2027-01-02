// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../../script/script.dart' show FigureRef;

/// A figure that can be picked as a line's speaker: its [ref] and the [name] it goes by.
typedef SpeakerChoice = ({FigureRef ref, String name});

/// The drawn icon of a speaker that is no single figure.
IconId speakerIconOf(LineSpeaker speaker) => switch (speaker) {
      NarratorSpeaks() => KIcons.stories,
      OneOfSpeaks() => KIcons.group,
      _ => KIcons.surprise,
    };

/// How a line's [speaker] is called on a chip and in a message: the figure's name, "The
/// narrator", "One of: A, B", "Anyone"; an unknown kind by its word.
String speakerLabel(AppLocalizations l10n, LineSpeaker speaker) =>
    switch (speaker) {
      NarratorSpeaks() => l10n.speakerNarrator,
      FigureSpeaks(:final name) => name,
      OneOfSpeaks(:final figures) =>
        l10n.speakerOneOfLabel([for (final f in figures) f.name].join(', ')),
      AnyoneSpeaks() => l10n.speakerAnyone,
      OtherSpeaker(:final kind) => kind,
    };

/// "Who says it?" (ADR-0044): the story's [figures] with their cut-outs, then the narrator,
/// "One of these …" (with two or more figures: they are ticked, "Done" takes them) and
/// "Anyone". The picked speaker, or null when the sheet was closed. [current] is shown chosen.
Future<LineSpeaker?> pickSpeaker(BuildContext context,
        {required List<SpeakerChoice> figures, LineSpeaker? current}) =>
    showPaperSheet<LineSpeaker>(
      context,
      closeKey: 'speakerPickerClose',
      builder: (context) => _SpeakerPicker(figures: figures, current: current),
    );

class _SpeakerPicker extends StatefulWidget {
  const _SpeakerPicker({required this.figures, this.current});

  final List<SpeakerChoice> figures;
  final LineSpeaker? current;

  @override
  State<_SpeakerPicker> createState() => _SpeakerPickerState();
}

class _SpeakerPickerState extends State<_SpeakerPicker> {
  // "One of these …": the figures ticked so far; null while one speaker is picked.
  List<FigureRef>? _several;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Switches between one speaker and [several], from the top: what to do now is in the title.
  void _switchTo(List<FigureRef>? several) {
    setState(() => _several = several);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  // A figure's name can be longer than a stored speaker's: the ref says who it is.
  static FigureSpeaks _speakerOf(SpeakerChoice figure) => FigureSpeaks(
      String.fromCharCodes(
          figure.name.runes.take(StoryBriefLimits.maxSpeakerNameLength)),
      ref: figure.ref);

  void _startSeveral() {
    final current = widget.current;
    final present = {for (final f in widget.figures) f.ref};
    _switchTo([
      if (current is OneOfSpeaks)
        for (final f in current.figures)
          if (f.ref case final ref? when present.contains(ref)) ref,
    ]);
  }

  /// Ticks [figure] or takes its tick away; past the most a line may name nothing is added.
  void _tick(List<FigureRef> several, FigureRef figure) {
    if (!several.contains(figure) &&
        several.length >= StoryBriefLimits.maxLineSpeakers) {
      return;
    }
    setState(() => several.contains(figure)
        ? several.remove(figure)
        : several.add(figure));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final figures = widget.figures;
    final several = _several;
    final current = widget.current;
    bool chosen(SpeakerChoice figure) => several != null
        ? several.contains(figure.ref)
        : current is FigureSpeaks && current.ref == figure.ref;
    final tiles = <Widget>[
      for (final figure in figures)
        DrawnTile(
          key: ValueKey('speakerFigure-${figure.ref.id}'),
          label: figure.name,
          selected: chosen(figure),
          // The tile's full width: a narrow figure stands in its middle.
          picture: SizedBox.expand(
              child: FigureSprite(figure: FigureId(figure.ref.id))),
          onTap: () => several == null
              ? Navigator.of(context).pop<LineSpeaker>(_speakerOf(figure))
              : _tick(several, figure.ref),
        ),
      if (several == null) ...[
        DrawnTile(
          key: const ValueKey('speakerNarrator'),
          label: l10n.speakerNarrator,
          icon: KIcons.stories,
          selected: current is NarratorSpeaks,
          onTap: () =>
              Navigator.of(context).pop<LineSpeaker>(const NarratorSpeaks()),
        ),
        if (figures.length >= 2)
          DrawnTile(
            key: const ValueKey('speakerOneOf'),
            label: l10n.speakerOneOf,
            icon: KIcons.group,
            selected: current is OneOfSpeaks,
            onTap: _startSeveral,
          ),
        DrawnTile(
          key: const ValueKey('speakerAnyone'),
          label: l10n.speakerAnyone,
          caption: l10n.speakerAnyoneLine,
          icon: KIcons.surprise,
          selected: current is AnyoneSpeaks,
          onTap: () =>
              Navigator.of(context).pop<LineSpeaker>(const AnyoneSpeaks()),
        ),
      ],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The title scrolls with the tiles, so a low sheet (a phone held sideways, large
        // text) keeps room for them; the buttons of "One of these …" stay in view.
        Flexible(
          child: CustomScrollView(
              key: const ValueKey('speakerPickerList'),
              controller: _scroll,
              shrinkWrap: true,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: WrittenText(
                        several == null
                            ? l10n.speakerPickTitle
                            : l10n.speakerOneOfTitle,
                        key: const ValueKey('speakerPickerTitle'),
                        size: WrittenSize.title,
                        maxLines: 3),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.all(12),
                  sliver: SliverGrid(
                    gridDelegate: libraryGridOf(context),
                    delegate: SliverChildListDelegate(tiles),
                  ),
                ),
              ]),
        ),
        if (several != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 8,
              children: [
                KritzelButton(
                  key: const ValueKey('speakerOneOfBack'),
                  rank: ActionRank.secondary,
                  onPressed: () => _switchTo(null),
                  icon: KIcons.back,
                  label: l10n.speakerOneOfBack,
                ),
                KritzelButton(
                  key: const ValueKey('speakerOneOfDone'),
                  onPressed: several.length < 2
                      ? null
                      : () =>
                          Navigator.of(context).pop<LineSpeaker>(OneOfSpeaks([
                            for (final figure in figures)
                              if (several.contains(figure.ref))
                                _speakerOf(figure),
                          ])),
                  label: l10n.makerChooseDone,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
