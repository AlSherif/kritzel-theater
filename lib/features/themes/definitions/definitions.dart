// SPDX-License-Identifier: AGPL-3.0-or-later

/// Part `definitions` of the module `themes` (ADR-0031): the look's model and rules, the reader
/// of `assets/themes/` with its schema, the bundled source, the family's choice and its store,
/// and the font licences. Uses no other part.
library;

export 'definitions_model.dart';
export 'presentation/look_providers.dart'
    show
        lookSourceProvider,
        lookCatalogProvider,
        lookChoiceStoreProvider,
        initialLookChoiceProvider,
        LookChoiceNotifier,
        lookChoiceProvider,
        currentPresetProvider,
        lookMemoryStoreProvider,
        initialLookMemoryProvider,
        LookMemoryNotifier,
        lookMemoryProvider,
        interfaceSoundsProvider,
        soundMapProvider;
export 'presentation/theme_licences.dart' show registerThemeLicences;
