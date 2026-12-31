// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import '../features/theater/theater.dart'
    show
        CaptionBackground,
        CaptionInks,
        CaptionLight,
        StageDress,
        StageMark,
        stageDressProvider;
import '../features/themes/themes.dart';

/// Fills the stage's dress port ([StageDress], ADR-0043) with the family's look: the captions'
/// plate, bubble and letters and the frame's marks, actions and notes are `themes`' components
/// in the look around them. Part of `appOverrides()`.
List<Override> stageDressOverrides() =>
    [stageDressProvider.overrideWithValue(const LookStageDress())];

/// The stage's dress in the app's look (plan design-settings-theater, Decision 11): `themes`
/// draws the subtitle's plate and the speech bubble in the preset's medium and gives the
/// caption's text style; the frame's marks are overlay marks (drawn in an overlay colour over
/// its under-stroke, so they read on the black frame and on any picture), the ways on at a
/// show's end the look's actions and its notes paper notes. It reads the look of the place it
/// is built in, so the stage settings' preview shows the family's look inside the parents'
/// area.
final class LookStageDress implements StageDress {
  const LookStageDress();

  static CaptionTone _tone(CaptionLight tone) =>
      tone == CaptionLight.night ? CaptionTone.night : CaptionTone.day;

  @override
  List<String> captionFonts(BuildContext context) =>
      KritzelThemeScope.of(context).readingFontFactors.keys.toList()..sort();

  @override
  CaptionInks captionInks(BuildContext context, CaptionLight tone) {
    final colours =
        CaptionColours.of(KritzelThemeScope.of(context), _tone(tone));
    return (
      plate: Color(colours.plate),
      text: Color(colours.text),
      line: Color(colours.line),
    );
  }

  @override
  double captionFill(BuildContext context, CaptionLight tone,
          CaptionBackground background) =>
      switch (background) {
        CaptionBackground.soft => CaptionFill.soft(
            CaptionColours.of(KritzelThemeScope.of(context), _tone(tone))),
        CaptionBackground.solid => CaptionFill.solid,
        CaptionBackground.textOnly => CaptionFill.none,
      };

  @override
  TextStyle captionText(BuildContext context,
          {required CaptionLight tone,
          required double fontSize,
          String? fontFamily,
          bool outlined = false}) =>
      captionTextStyleOf(context,
          tone: _tone(tone),
          fontSize: fontSize,
          fontFamily: fontFamily,
          outlined: outlined);

  @override
  Widget subtitlePlate(BuildContext context,
          {required CaptionLight tone,
          required double fill,
          required EdgeInsets padding,
          required Widget child}) =>
      CaptionPlate(
          tone: _tone(tone), fill: fill, padding: padding, child: child);

  @override
  Widget speechBubble(BuildContext context,
          {required CaptionLight tone,
          required double fill,
          Offset? tailTip,
          required EdgeInsets padding,
          required Widget child}) =>
      SpeechBubbleFrame(
          tone: _tone(tone),
          fill: fill,
          tailTip: tailTip,
          padding: padding,
          child: child);

  static IconId _icon(StageMark mark) => switch (mark) {
        StageMark.close => KIcons.close,
        StageMark.replay => KIcons.replay,
        StageMark.turnDevice => KIcons.turnDevice,
      };

  @override
  Widget frameMark(BuildContext context,
          {required StageMark mark,
          required String label,
          required VoidCallback onPressed}) =>
      Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Pressable(
          label: label,
          onPressed: onPressed,
          minWidth: 56,
          minHeight: 56,
          child: OverlayMark.icon(_icon(mark), size: 40),
        ),
      );

  @override
  Widget endAction(BuildContext context,
          {required String label,
          required IconData icon,
          Object? mark,
          required bool primary,
          required VoidCallback onPressed}) =>
      KritzelButton(
        label: label,
        icon: switch (mark) {
          final IconId id => id,
          final StageMark known => _icon(known),
          _ => null,
        },
        rank: primary ? ActionRank.primary : ActionRank.secondary,
        onPressed: onPressed,
      );

  @override
  Widget frameNote(BuildContext context,
          {required StageMark mark, required String text}) =>
      PaperNote(text, icon: _icon(mark));
}
