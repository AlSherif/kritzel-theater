# Kritzel-Theater

Turn kids' drawings into animated paper-puppet stories.

Photograph a drawing, and Kritzel-Theater cuts out the figures on the device, names them, writes a short story from a
typed or spoken idea (or your own lines), and performs it as a puppet show with captions and voices. Made for parents
and kids to use together on phones and tablets (Android and iOS), in German and English.

> **Status:** early development. There is no release yet; see [TASKS.md](TASKS.md) for the roadmap.

## Privacy

Kids' drawings stay on the device. Only when a parent has agreed does the app send the cropped drawing or a story
request to an AI model, through the parent's own [OpenRouter](https://openrouter.ai) account and with provider data
collection turned off. No accounts, no analytics, no tracking.

## Build

Requirements: [Flutter](https://docs.flutter.dev/get-started/install) 3.50 (stable), Python 3 for the repository checks.

```bash
flutter pub get        # dependencies, also generates the German/English strings
flutter run --flavor play   # on an Android device or emulator (the Play flavour)
flutter run                 # on an iOS device or simulator (one build)
```

Checks (all run in CI):

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
python3 scripts/check_boundaries.py   # module boundaries, see docs/architecture
python3 scripts/check_spdx.py         # licence header in every source file
scripts/check_licenses.sh             # dependency licences (needs: dart pub global activate very_good_cli)
```

Platform tests (`.github/workflows/platform.yml`) run the integration tests in `integration_test/` on an iOS simulator
and an Android emulator, phone and tablet. Every run uploads screenshots, a debug APK to install on an Android phone and
an iOS simulator app; download them from the run's *Artifacts* section (linked from the pull request's checks).

## Documentation

- [Architecture](docs/architecture/architecture.md): goals, context, modules and decisions (ADRs)
- [FIRST_DRAFT.md](FIRST_DRAFT.md): product decisions and research
- [TASKS.md](TASKS.md): roadmap

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) first: every contributor signs a
Contributor License Agreement once. Everyone taking part follows our [Code of Conduct](CODE_OF_CONDUCT.md).

## License

[GNU Affero General Public License v3.0 or later](LICENSE) (AGPL-3.0-or-later).
