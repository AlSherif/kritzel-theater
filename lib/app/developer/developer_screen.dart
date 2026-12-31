// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import '../../features/themes/themes.dart'
    show
        ActionRank,
        KIcons,
        KritzelButton,
        PaperCard,
        PaperRow,
        ParentPage,
        themedRoute;
import 'image_check_row.dart';
import 'test_pack_install.dart';

/// The developer entry of the settings hub, shown only in a developer build (`if (kritzelDev)`
/// in `settings_screen.dart`; plan ai-wishes-and-test-stories, ADR-0029).
class DeveloperEntry extends StatelessWidget {
  const DeveloperEntry({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PaperRow(
      key: const ValueKey('settingsDeveloper'),
      icon: KIcons.developer,
      title: l10n.settingsDeveloper,
      hint: l10n.settingsDeveloperHint,
      onTap: () => Navigator.of(context)
          .push(themedRoute<void>((_) => const DeveloperScreen())),
    );
  }
}

/// "Developer" (developer builds only): "Load test stories" loads the test pack pushed with
/// `scripts/push_test_pack.py` into the library ([loadTestPack]), "Load demo pack" the demo pack
/// pushed with its `--demo` ([loadDemoPack]; plan replace-real-drawings, Decision 18); each says
/// what it did, and the folders they read are shown, so the developer sees where a push must
/// land. "Image check" ([ImageCheckRow], plan image-check) tries the image check on the library.
class DeveloperScreen extends ConsumerStatefulWidget {
  const DeveloperScreen(
      {super.key, this.folders, this.load, this.demoFolders, this.loadDemo});

  /// The folders to read; [testPackFolders] when null (tests pass their own).
  final Future<List<Directory>> Function()? folders;

  /// Loads the pack from the folders; [loadTestPack] with the app's container when null.
  final Future<TestPackResult> Function(List<Directory> folders)? load;

  /// The demo pack's folders; [demoPackFolders] when null.
  final Future<List<Directory>> Function()? demoFolders;

  /// Loads the demo pack from its folders; [loadDemoPack] with the app's container when null.
  final Future<TestPackResult> Function(List<Directory> folders)? loadDemo;

  @override
  ConsumerState<DeveloperScreen> createState() => _DeveloperScreenState();
}

class _DeveloperScreenState extends ConsumerState<DeveloperScreen> {
  late final Future<List<Directory>> _folders =
      (widget.folders ?? testPackFolders)();
  late final Future<List<Directory>> _demoFolders =
      (widget.demoFolders ?? demoPackFolders)();
  TestPackResult? _result;
  TestPackResult? _demoResult;
  var _loading = false;
  var _loadingDemo = false;

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await _run(
        _folders,
        widget.load ??
            (folders) => loadTestPack(ProviderScope.containerOf(context),
                folders: folders));
    if (!mounted) return;
    setState(() {
      _loading = false;
      _result = result;
    });
  }

  Future<void> _loadDemo() async {
    setState(() => _loadingDemo = true);
    final result = await _run(
        _demoFolders,
        widget.loadDemo ??
            (folders) => loadDemoPack(ProviderScope.containerOf(context),
                folders: folders));
    if (!mounted) return;
    setState(() {
      _loadingDemo = false;
      _demoResult = result;
    });
  }

  Future<TestPackResult> _run(Future<List<Directory>> folders,
      Future<TestPackResult> Function(List<Directory>) load) async {
    try {
      final read = await folders;
      if (!mounted) return const TestPackFailed('closed');
      return await load(read);
    } on Object catch (error) {
      return TestPackFailed('${error.runtimeType}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return ParentPage(
      key: const ValueKey(developerMarker),
      title: l10n.settingsDeveloper,
      screenId: 'developer',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.developerTestPackHow, style: textTheme.bodyLarge),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: KritzelButton(
              key: const ValueKey('developerLoadTestStories'),
              label: l10n.developerLoadTestStories,
              icon: KIcons.download,
              busy: _loading,
              onPressed: _loading ? null : _load,
            ),
          ),
          if (_result case final result?) ...[
            const SizedBox(height: 16),
            _ResultCard(
                textKey: const ValueKey('developerTestPackResult'),
                text: _resultText(l10n, result)),
          ],
          const SizedBox(height: 24),
          Text(l10n.developerTestPackFolders, style: textTheme.titleMedium),
          const SizedBox(height: 8),
          _Folders(
              textKey: const ValueKey('developerTestPackFolders'),
              folders: _folders),
          const SizedBox(height: 32),
          Text(l10n.developerDemoPackHow, style: textTheme.bodyLarge),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: KritzelButton(
              key: const ValueKey('developerLoadDemoPack'),
              label: l10n.developerLoadDemoPack,
              icon: KIcons.pictures,
              rank: ActionRank.secondary,
              busy: _loadingDemo,
              onPressed: _loadingDemo ? null : _loadDemo,
            ),
          ),
          if (_demoResult case final result?) ...[
            const SizedBox(height: 16),
            _ResultCard(
                textKey: const ValueKey('developerDemoPackResult'),
                text: _resultText(l10n, result)),
          ],
          const SizedBox(height: 24),
          Text(l10n.developerTestPackFolders, style: textTheme.titleMedium),
          const SizedBox(height: 8),
          _Folders(
              textKey: const ValueKey('developerDemoPackFolders'),
              folders: _demoFolders),
          const SizedBox(height: 32),
          const ImageCheckRow(),
        ],
      ),
    );
  }
}

/// What a load did, in a card.
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.textKey, required this.text});

  final Key textKey;
  final String text;

  @override
  Widget build(BuildContext context) => PaperCard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(text,
              key: textKey, style: Theme.of(context).textTheme.titleMedium),
        ),
      );
}

/// The folders a load reads, one per line, selectable.
class _Folders extends StatelessWidget {
  const _Folders({required this.textKey, required this.folders});

  final Key textKey;
  final Future<List<Directory>> folders;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Directory>>(
        future: folders,
        builder: (context, snapshot) => SelectableText(
          [for (final f in snapshot.data ?? const []) f.path].join('\n'),
          key: textKey,
        ),
      );
}

String _resultText(AppLocalizations l10n, TestPackResult result) =>
    switch (result) {
      TestPackMissing(:final folders) =>
        l10n.developerTestPackMissing(folders.join('\n')),
      TestPackLoaded(:final stories, :final removed, :final cannotPlay) =>
        l10n.developerTestPackLoaded(stories, removed, cannotPlay),
      DemoPackLoaded(:final drawings, :final stories, :final cannotPlay) =>
        l10n.developerDemoPackLoaded(drawings, stories, cannotPlay),
      TestPackFailed(:final reason) => l10n.developerTestPackFailed(reason),
    };
