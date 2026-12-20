// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

/// The editor's arrangement of its [canvas], [path] and [panel]: on a tablet or in landscape the
/// path under the canvas and the panel beside them; on a phone in portrait the canvas and the
/// path above the panel.
///
/// [keyboard] (the keyboard's height, read above the Scaffold, which takes it out of its body)
/// doesn't count: on a phone in portrait it leaves less height than width, and turning to the
/// wide layout would rebuild the field being typed into, which loses its focus and closes the
/// keyboard again. While the keyboard is open on a phone in portrait only the panel shows (the
/// canvas and the path kept, so nothing is rebuilt): above the keyboard of a small phone or at
/// a large text size they would leave the field no room.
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
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final height = constraints.maxHeight + keyboard;
        if (constraints.maxWidth > height) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      Expanded(child: Center(child: canvas)),
                      const SizedBox(height: 8),
                      path,
                    ]),
                  )),
              Expanded(flex: 2, child: panel),
            ],
          );
        }
        final typing = keyboard > 0;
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
