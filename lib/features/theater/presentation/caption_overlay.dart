// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/stage_port.dart';
import 'stage_geometry.dart';

/// The caption band at the bottom of the stage box: paper color, about 5 % of the stage height
/// as font size, at most three lines. A role's line starts with its name in bold; the narrator's
/// line is italic, without a name. Nothing is shown while there is no caption.
class CaptionOverlay extends StatelessWidget {
  const CaptionOverlay({
    super.key,
    required this.caption,
    required this.stageHeight,
  });

  final ValueListenable<Caption?> caption;

  /// Height of the stage box (logical pixels); the font scales with it.
  final double stageHeight;

  static const paper = Color(0xFFFFF8E7);
  static const ink = Color(0xFF2B2118);

  @override
  Widget build(BuildContext context) {
    final fontSize = stageHeight * StageGeometry.captionFontFraction;
    return ValueListenableBuilder<Caption?>(
      valueListenable: caption,
      builder: (context, current, _) {
        if (current == null) return const SizedBox.shrink();
        final speaker = current.speakerName;
        return Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            key: const ValueKey('caption'),
            width: double.infinity,
            margin: EdgeInsets.all(fontSize * 0.4),
            padding: EdgeInsets.symmetric(
                horizontal: fontSize * 0.8, vertical: fontSize * 0.4),
            decoration: BoxDecoration(
              color: paper.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(fontSize * 0.5),
              boxShadow: const [
                BoxShadow(blurRadius: 6, color: Color(0x40000000)),
              ],
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  if (speaker != null)
                    TextSpan(
                      text: '$speaker: ',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  TextSpan(
                    text: current.text,
                    style: speaker == null
                        ? const TextStyle(fontStyle: FontStyle.italic)
                        : null,
                  ),
                ],
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              // The band scales with the stage; a large system text size still counts, capped
              // so three lines stay on the stage.
              textScaler:
                  MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
              style: TextStyle(fontSize: fontSize, height: 1.25, color: ink),
            ),
          ),
        );
      },
    );
  }
}
