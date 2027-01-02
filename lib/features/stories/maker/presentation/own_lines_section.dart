// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/audio/audio.dart' show DictationButton;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../library/library.dart';
import '../../script/script.dart' show FigureRef;
import '../../writing/writing.dart'
    show maxMakerLineLength, maxMakerOwnLines, onOneLine, ownLineTooLong;
import 'speaker_picker.dart';

/// "My own lines" (ADR-0044): one row per line, each with its speaker picked first. "Add a
/// line" opens the speaker picker and then the new row with its field focused; a row shows its
/// speaker as a chip (a tap picks again), its words (typed, or said through the row's own
/// microphone), an arrow up and one down that move it one place (dragged by them, it goes
/// anywhere) and a delete button. A row whose figure the story no longer
/// has is marked ([gone]) until the family picks again or deletes it. The words are kept as
/// typed: nothing in them is read as a name.
///
/// The rows live here while the section is shown (their fields and focus); every change is
/// reported through [onChanged] ([typed] while the family types).
class OwnLinesSection extends StatefulWidget {
  const OwnLinesSection({
    super.key,
    required this.rows,
    required this.figures,
    required this.dictationLanguage,
    required this.onChanged,
    this.checkGone = true,
  });

  /// The rows to start from.
  final List<OwnLine> rows;

  /// The story's figures that can be picked, in the order the picker shows them.
  final List<SpeakerChoice> figures;
  final String dictationLanguage;
  final void Function(List<OwnLine> rows, {required bool typed}) onChanged;

  /// Whether rows are marked whose figure is not among [figures] (off until the library was
  /// read).
  final bool checkGone;

  @override
  State<OwnLinesSection> createState() => OwnLinesSectionState();
}

class _Row {
  _Row(this.id, OwnLine line)
      : speaker = line.speaker,
        line = line,
        text = TextEditingController(text: line.text);

  final int id;
  LineSpeaker speaker;

  /// The line as it came, for what this version doesn't know of it.
  final OwnLine line;
  final TextEditingController text;
  final focus = FocusNode();

  /// Around the arrows: whether the keyboard is on one of them, and the way back to it.
  final up = FocusNode(canRequestFocus: false, skipTraversal: true);
  final down = FocusNode(canRequestFocus: false, skipTraversal: true);

  /// The row on the page, to keep it in view when it moves.
  final box = GlobalKey();

  /// Whether the words are more than a line may have.
  late bool tooLong = ownLineTooLong(text.text);

  OwnLine get value => line.withSpeaker(speaker).withText(text.text);

  void dispose() {
    text.dispose();
    focus.dispose();
    up.dispose();
    down.dispose();
  }
}

class OwnLinesSectionState extends State<OwnLinesSection> {
  var _nextId = 0;
  late final List<_Row> _rows = [
    for (final line in widget.rows) _Row(_nextId++, line),
  ];

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _typed(_Row row) {
    // The row may have got over its length, or back under it.
    if (ownLineTooLong(row.text.text) != row.tooLong) {
      setState(() => row.tooLong = !row.tooLong);
    }
    _report(typed: true);
  }

  void _report({bool typed = false}) =>
      widget.onChanged([for (final row in _rows) row.value], typed: typed);

  /// The row of the request's own line [line] (rows with words, 0 first); null when gone.
  _Row? _rowOfLine(int line) {
    final written = [
      for (final row in _rows)
        if (row.text.text.trim().isNotEmpty) row,
    ];
    return line >= 0 && line < written.length ? written[line] : null;
  }

  /// Shows the request's own line [line] with its field focused and its words selected.
  void focusLine(int line) {
    final row = _rowOfLine(line);
    if (row == null) return;
    row.focus.requestFocus();
    row.text.selection =
        TextSelection(baseOffset: 0, extentOffset: row.text.text.length);
  }

  /// Deletes the request's own line [line].
  void removeLine(int line) {
    final row = _rowOfLine(line);
    if (row != null) _delete(row);
  }

  Map<FigureRef, String?> get _present =>
      {for (final figure in widget.figures) figure.ref: figure.name};

  List<FigureSpeaks> _goneOf(_Row row) =>
      widget.checkGone ? goneSpeakers(row.speaker, _present) : const [];

  Future<void> _add() async {
    if (_rows.length >= maxMakerOwnLines) return;
    FocusScope.of(context).unfocus();
    final speaker = await pickSpeaker(context, figures: widget.figures);
    if (speaker == null || !mounted) return;
    final row = _Row(_nextId++, OwnLine(speaker, ''));
    setState(() => _rows.add(row));
    _report();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _rows.contains(row)) row.focus.requestFocus();
    });
  }

  Future<void> _repick(_Row row) async {
    final speaker = await pickSpeaker(context,
        figures: widget.figures, current: row.speaker);
    if (speaker == null || !mounted || !_rows.contains(row)) return;
    setState(() => row.speaker = speaker);
    _report();
  }

  /// Changes the rows' order or number. A row's field is built anew when its place changes, so
  /// one that is typed in gives the focus up and takes it again: the keyboard stays with it.
  void _rearrange(VoidCallback change) {
    final typing = _rows.where((row) => row.focus.hasFocus).firstOrNull;
    typing?.focus.unfocus();
    setState(change);
    if (typing == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _rows.contains(typing)) typing.focus.requestFocus();
    });
  }

  void _delete(_Row row) {
    _rearrange(() => _rows.remove(row));
    // The field may still hold the focus for this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
    _report();
  }

  void _move(int from, int to) {
    _rearrange(() => _rows.insert(to, _rows.removeAt(from)));
    _report();
  }

  /// Moves [row] one place ([by] -1: up, 1: down) and keeps it in view. A keyboard that is on
  /// an arrow stays on it, or goes to the other one at the end of the list.
  void _step(_Row row, int by) {
    final from = _rows.indexOf(row);
    final to = from + by;
    if (from < 0 || to < 0 || to >= _rows.length) return;
    final onArrow = row.up.hasFocus || row.down.hasFocus;
    _move(from, to);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_rows.contains(row)) return;
      if (onArrow) {
        final there = by < 0 ? row.up : row.down;
        final back = by < 0 ? row.down : row.up;
        (there.traversalDescendants.firstOrNull ??
                back.traversalDescendants.firstOrNull)
            ?.requestFocus();
      }
      // Only as far as needed: at once to its end, then to its start.
      for (final policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        if (row.box.currentContext case final context?) {
          Scrollable.ensureVisible(context, alignmentPolicy: policy);
        }
      }
    });
  }

  /// Said words join the row's own, after a blank; the row keeps to its length.
  void _said(_Row row, String said) {
    if (!_rows.contains(row)) return;
    final text = row.text.text.trimRight();
    var joined = onOneLine(text.isEmpty ? said : '$text $said');
    if (joined.runes.length > maxMakerLineLength) {
      joined = String.fromCharCodes(joined.runes.take(maxMakerLineLength));
    }
    row.text.text = joined;
    row.tooLong = false;
    row.text.selection = TextSelection.collapsed(offset: joined.length);
    _report();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final full = _rows.length >= maxMakerOwnLines;
    return Column(
      key: const ValueKey('makerOwnLines'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_rows.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(l10n.makerOwnLinesEmpty,
                key: const ValueKey('makerOwnLinesEmpty'),
                style: Theme.of(context).textTheme.bodyMedium),
          ),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: _rows.length,
          onReorderItem: _move,
          itemBuilder: (context, i) => Padding(
            key: ValueKey(_rows[i].id),
            padding: const EdgeInsets.only(bottom: 12),
            child: KeyedSubtree(key: _rows[i].box, child: _rowOf(context, i)),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: KritzelButton(
            key: const ValueKey('ownLineAdd'),
            rank: ActionRank.secondary,
            onPressed: full ? null : _add,
            icon: KIcons.add,
            label: l10n.makerOwnLinesAdd,
          ),
        ),
        if (full)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                l10n.makerOwnLinesTooMuch(maxMakerOwnLines, maxMakerLineLength),
                key: const ValueKey('makerOwnLinesFull'),
                style: Theme.of(context).textTheme.bodyMedium),
          ),
      ],
    );
  }

  Widget _rowOf(BuildContext context, int i) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final row = _rows[i];
    final gone = _goneOf(row);
    final speaker = namedNow(row.speaker, _present);
    return KritzelThemeScope.of(context).shapes.surface(
          SurfaceKind.note,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Tooltip(
                      message: l10n.makerLineSpeakerChange,
                      child: ActionChip(
                        key: ValueKey('ownLineSpeaker-$i'),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        avatar: speaker is FigureSpeaks && speaker.ref != null
                            ? SizedBox.square(
                                dimension: 24,
                                child: FigureSprite(
                                    figure: FigureId(speaker.ref!.id)))
                            : DrawnIcon(speakerIconOf(speaker), size: 22),
                        // "One of: …" with two names needs more than a line on a phone.
                        label: Text(speakerLabel(l10n, speaker),
                            maxLines: 3,
                            softWrap: true,
                            overflow: TextOverflow.ellipsis),
                        onPressed: () => _repick(row),
                      ),
                    ),
                  ),
                ),
                // A tap moves the row one place; dragged by its arrows it goes anywhere. Held, they
                // show no tooltip: that would take the drag away.
                ReorderableDragStartListener(
                  index: i,
                  child: TooltipTheme(
                    data: TooltipTheme.of(context)
                        .copyWith(triggerMode: TooltipTriggerMode.manual),
                    child: Row(
                      key: ValueKey('ownLineMove-$i'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Focus(
                          focusNode: row.up,
                          child: IconAction(
                            key: ValueKey('ownLineUp-$i'),
                            icon: KIcons.up,
                            label: l10n.makerLineUp,
                            onPressed: i == 0 ? null : () => _step(row, -1),
                          ),
                        ),
                        Focus(
                          focusNode: row.down,
                          child: IconAction(
                            key: ValueKey('ownLineDown-$i'),
                            icon: KIcons.down,
                            label: l10n.makerLineDown,
                            onPressed: i == _rows.length - 1
                                ? null
                                : () => _step(row, 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconAction(
                  key: ValueKey('ownLineDelete-$i'),
                  icon: KIcons.delete,
                  label: l10n.makerLineDelete,
                  onPressed: () => _delete(row),
                ),
              ]),
              if (gone.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const DrawnIcon(KIcons.warning, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            l10n.makerLineGone(
                                [for (final f in gone) f.name].join(', ')),
                            key: ValueKey('ownLineGone-$i'),
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: theme.colorScheme.error)),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: TextField(
                    key: ValueKey('ownLineText-$i'),
                    controller: row.text,
                    focusNode: row.focus,
                    minLines: 1,
                    maxLines: 3,
                    maxLength: maxMakerLineLength,
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.done,
                    textCapitalization: TextCapitalization.sentences,
                    // A pasted line break becomes a blank: a row is one line.
                    inputFormatters: [
                      TextInputFormatter.withFunction((_, next) =>
                          next.text.contains(RegExp(r'[\r\n]'))
                              ? TextEditingValue(
                                  text: onOneLine(next.text),
                                  selection: TextSelection.collapsed(
                                      offset: onOneLine(next.text).length))
                              : next),
                    ],
                    decoration: InputDecoration(
                      hintText: l10n.makerLineHint,
                      counterText: '',
                      // The field counts what is seen, the limit what is sent (an emoji can be
                      // seven characters): a row over it says why "Write" waits.
                      errorText: row.tooLong
                          ? l10n.makerOwnLinesTooMuch(
                              maxMakerOwnLines, maxMakerLineLength)
                          : null,
                      errorMaxLines: 3,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => _typed(row),
                  ),
                ),
                const SizedBox(width: 12),
                DictationButton(
                  key: ValueKey('ownLineDictate-${row.id}'),
                  language: widget.dictationLanguage,
                  onText: (said) => _said(row, said),
                ),
              ]),
            ],
          ),
        );
  }
}

/// The story's figures a line's speaker can be picked from (ADR-0044): the chosen figures,
/// then the figures standing on the chosen stage sets, each once, plates left out; a figure
/// goes by its name in the library, else by the one it has where it stands, else by
/// [unnamed].
List<SpeakerChoice> speakerChoicesOf({
  required Iterable<FigureRef> chosen,
  required Iterable<({FigureRef figure, String? name})> placed,
  required Map<FigureId, Figure> library,
  required String unnamed,
}) {
  final names = <FigureRef, String?>{};
  for (final ref in chosen) {
    names.putIfAbsent(ref, () => null);
  }
  for (final p in placed) {
    names.update(p.figure, (name) => name ?? p.name, ifAbsent: () => p.name);
  }
  String? named(String? name) =>
      name == null || name.trim().isEmpty ? null : name.trim();
  return [
    for (final MapEntry(key: ref, value: placedName) in names.entries)
      if (library[FigureId(ref.id)] case final figure? when !figure.isPlate)
        (
          ref: ref,
          name: named(figure.name) ?? named(placedName) ?? unnamed,
        ),
  ];
}
