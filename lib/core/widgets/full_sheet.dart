// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import 'glyph.dart';

import '../l10n/app_localizations.dart';

/// Shows a modal bottom sheet that can grow to the full height (plan exploration-fixes, U25):
/// it keeps the status bar free (`useSafeArea`), has a drag handle and a 48 px close button
/// (key [closeKey], tooltip "Close") on top, and the keyboard pushes it up. With [messenger] it
/// has its own [ScaffoldMessenger], so the snack bars of its content show above it (not behind
/// it on the page); it then always takes the full height. The content scrolls itself.
Future<T?> showFullSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String closeKey = 'sheetClose',
  bool messenger = false,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        final sheet = Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetTop(closeKey: closeKey),
              Flexible(child: Builder(builder: builder)),
            ],
          ),
        );
        return messenger
            ? ScaffoldMessenger(
                child: Scaffold(
                    backgroundColor: Colors.transparent,
                    resizeToAvoidBottomInset: false,
                    body: sheet),
              )
            : sheet;
      },
    );

/// The top of a full sheet: the drag handle in the middle and the close button at the end.
class SheetTop extends StatelessWidget {
  const SheetTop({super.key, this.closeKey = 'sheetClose'});

  final String closeKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The look of Material's drag handle (the whole sheet can be dragged).
          ExcludeSemantics(
            child: Container(
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          PositionedDirectional(
            top: 0,
            end: 4,
            child: IconButton(
              key: ValueKey(closeKey),
              tooltip: AppLocalizations.of(context).sheetClose,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              icon: const Glyph(GlyphId.close),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }
}
