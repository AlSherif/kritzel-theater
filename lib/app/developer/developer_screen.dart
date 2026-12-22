// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_localizations.dart';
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
/// `scripts/push_test_pack.py` into the library ([loadTestPack]) and says what it did; the
/// folders it reads are shown, so the developer sees where a push must land.
class DeveloperScreen extends ConsumerStatefulWidget {
  const DeveloperScreen({super.key, this.folders, this.load});

  /// The folders to read; [testPackFolders] when null (tests pass their own).
  final Future<List<Directory>> Function()? folders;

  /// Loads the pack from the folders; [loadTestPack] with the app's container when null.
  final Future<TestPackResult> Function(List<Directory> folders)? load;

  @override
  ConsumerState<DeveloperScreen> createState() => _DeveloperScreenState();
}

class _DeveloperScreenState extends ConsumerState<DeveloperScreen> {
  late final Future<List<Directory>> _folders =
      (widget.folders ?? testPackFolders)();
  TestPackResult? _result;
  var _loading = false;

  Future<void> _load() async {
    setState(() => _loading = true);
    TestPackResult result;
    try {
      final folders = await _folders;
      if (!mounted) return;
      final container = ProviderScope.containerOf(context);
      result = await (widget.load ??
          (folders) => loadTestPack(container, folders: folders))(folders);
    } on Object catch (error) {
      result = TestPackFailed('${error.runtimeType}');
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _result = result;
    });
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
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          _resultText(l10n, result),
                          key: const ValueKey('developerTestPackResult'),
                          style: textTheme.titleMedium,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(l10n.developerTestPackFolders,
                      style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  FutureBuilder<List<Directory>>(
                    future: _folders,
                    builder: (context, snapshot) => SelectableText(
                      [for (final f in snapshot.data ?? const []) f.path]
                          .join('\n'),
                      key: const ValueKey('developerTestPackFolders'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _resultText(AppLocalizations l10n, TestPackResult result) =>
    switch (result) {
      TestPackMissing(:final folders) =>
        l10n.developerTestPackMissing(folders.join('\n')),
      TestPackLoaded(:final stories, :final removed, :final cannotPlay) =>
        l10n.developerTestPackLoaded(stories, removed, cannotPlay),
      TestPackFailed(:final reason) => l10n.developerTestPackFailed(reason),
    };
