// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// The editor's arrangement of its [canvas], [path] and [panel]: on a tablet or in landscape the
/// path under the canvas and the panel beside them; on a phone in portrait the canvas and the
/// path above the panel.
///
/// The arrangement follows the screen's shape, so the keyboard doesn't change it (turning to
/// the wide layout would rebuild the field being typed into, which loses its focus and closes
/// the keyboard again). While the keyboard ([keyboard]: its height) is open on a phone in
/// portrait only the panel shows (the canvas and the path kept, so nothing is rebuilt): above
/// the keyboard of a small phone or at a large text size they would leave the field no room. On
/// a phone held sideways the path goes while the keyboard is open: it has no room there.
class StageSetEditorLayout extends StatelessWidget {
  const StageSetEditorLayout({
    super.key,
    required this.canvas,
    required this.path,
    required this.panel,
    required this.keyboard,
  });

  final Widget canvas;
  final Widget path;
  final Widget panel;
  final double keyboard;

  @override
  Widget build(BuildContext context) => Builder(builder: (context) {
        // By the screen's shape, not the room left: neither the keyboard nor the heading's
        // height flips the arrangement.
        final size = MediaQuery.sizeOf(context);
        final typing = keyboard > 0;
        if (size.width > size.height) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      Expanded(child: Center(child: canvas)),
                      Visibility(
                          visible: !typing || size.shortestSide >= 600,
                          maintainState: true,
                          child: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: path)),
                    ]),
                  )),
              Expanded(flex: 2, child: panel),
            ],
          );
        }
        return Column(children: [
          Visibility(
              visible: !typing,
              maintainState: true,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: canvas)),
          Visibility(
              visible: !typing,
              maintainState: true,
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: path)),
          Expanded(child: panel),
        ]);
      });
}
