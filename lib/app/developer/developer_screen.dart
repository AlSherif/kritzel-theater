// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
import 'image_check_row.dart';
import 'test_pack_install.dart';

/// The developer entry of the settings hub, shown only in a developer build (`if (kritzelDev)`
/// in `settings_screen.dart`; plan ai-wishes-and-test-stories, ADR-0029).
class DeveloperEntry extends StatelessWidget {
  const DeveloperEntry({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: ListTile(
          key: const ValueKey('settingsDeveloper'),
          minTileHeight: 88,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          leading: const Icon(Icons.build_outlined, size: 40),
          title: Text(l10n.settingsDeveloper,
              style: Theme.of(context).textTheme.titleLarge),
          subtitle: Text(l10n.settingsDeveloperHint),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DeveloperScreen())),
        ),
      ),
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
    return Scaffold(
      key: const ValueKey(developerMarker),
      appBar: AppBar(title: Text(l10n.settingsDeveloper)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.developerTestPackHow, style: textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const ValueKey('developerLoadTestStories'),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(64)),
                    icon: _loading
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 3))
                        : const Icon(Icons.download),
                    label: Text(l10n.developerLoadTestStories),
                    onPressed: _loading ? null : _load,
                  ),
                  if (_result case final result?) ...[
                    const SizedBox(height: 16),
                    _ResultCard(
                        textKey: const ValueKey('developerTestPackResult'),
                        text: _resultText(l10n, result)),
                  ],
                  const SizedBox(height: 24),
                  Text(l10n.developerTestPackFolders,
                      style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  _Folders(
                      textKey: const ValueKey('developerTestPackFolders'),
                      folders: _folders),
                  const SizedBox(height: 32),
                  Text(l10n.developerDemoPackHow, style: textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    key: const ValueKey('developerLoadDemoPack'),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(64)),
                    icon: _loadingDemo
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 3))
                        : const Icon(Icons.collections_outlined),
                    label: Text(l10n.developerLoadDemoPack),
                    onPressed: _loadingDemo ? null : _loadDemo,
                  ),
                  if (_demoResult case final result?) ...[
                    const SizedBox(height: 16),
                    _ResultCard(
                        textKey: const ValueKey('developerDemoPackResult'),
                        text: _resultText(l10n, result)),
                  ],
                  const SizedBox(height: 24),
                  Text(l10n.developerTestPackFolders,
                      style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  _Folders(
                      textKey: const ValueKey('developerDemoPackFolders'),
                      folders: _demoFolders),
                  const SizedBox(height: 32),
                  const ImageCheckRow(),
                ],
              ),
            ),
          ),
        ),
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
  Widget build(BuildContext context) => Card(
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
