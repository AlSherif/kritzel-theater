# The F-Droid build

Kritzel-Theater has two Android builds, the product flavours `play` (Google Play) and `fdroid` (F-Droid), dimension
`store` in `android/app/build.gradle.kts` (plan
[build-flavours](../docs/plans/m5-easy-ai-access-content-safety-4-build-flavours.md),
[ADR-0027](../docs/architecture/adr/0027-kritzel-ai-per-install-keys.md) decision 6). iOS has one build. A third
flavour, `lab`, is the developer story player (`tool/story_player_main.dart`) under its own id, never a store build.

| | Play (`--flavor play`, `lib/main.dart`) | F-Droid (`--flavor fdroid`, `lib/main_fdroid.dart`) |
| --- | --- | --- |
| The app (scan, library, stories, theater, voices) | yes | yes |
| AI with the parent's own OpenRouter key | yes | yes |
| Kritzel AI (per-install keys, Play Integrity) | yes (plan kritzel-ai-provider) | no |
| Subscription (Play Billing) | yes (plan subscription) | no |
| Google proprietary code | only Play Integrity and Play Billing, owner's exception (CLAUDE.md) | none |

Both have the same application id, `app.kritzeltheater.kritzel_theater`; F-Droid signs with its own key, so the two
never install over each other.

## How Play-only code stays out

- **Kotlin and native libraries:** Play-only code sits in `android/app/src/play/`, its libraries are
  `playImplementation(...)` dependencies (today Play Integrity, `AiAccessPlayIntegrityChannel.kt`, registered by
  `src/play/…/FlavourChannels.kt`). `src/fdroid/` adds only an empty `FlavourChannels.kt`.
- **Dart:** the store builds' adapters are wired only in `lib/app/store_wiring.dart`, which only `lib/main.dart`
  imports; it takes a module's store-only code from the module's store entry `<module>_store.dart` (today
  `ai_access_store.dart` with the parts `kritzel_ai`, Kritzel AI, and `purchases`, its subscription), which only it may
  import (`scripts/check_boundaries.py`). `lib/main_fdroid.dart` starts the same app (`runKritzelTheater(StoreBuild.fdroid)`) without them.
- **Plugins:** Flutter registers every plugin in `pubspec.yaml` for every flavour, so a Play-only plugin has to leave
  the F-Droid tree's `pubspec.yaml`. [`play_only_packages.txt`](play_only_packages.txt) lists those packages: `in_app_purchase` and its platform
  packages (plan subscription). `in_app_purchase_android` brings Google's Play Billing library
  (`com.android.billingclient:billing`) as a native dependency of the plugin, so it is in the Play APK only once the
  plugin is gone from the F-Droid tree; `check_fdroid_apk.py` confirms that.
- **Guards:**
  - `test/architecture/fdroid_closure_test.dart` (in every `flutter test`) fails when a file that
    `lib/main_fdroid.dart` reaches imports a listed package, `store_wiring.dart`, a module's store entry or a file of
    `ai_access/kritzel_ai/` or `ai_access/purchases/`;
  - `scripts/fdroid_prepare.py --check` does the same in a build tree, and after preparing it checks that
    `pubspec.lock` holds none of the listed packages;
  - `scripts/check_fdroid_apk.py` fails when the APK defines a class under `com/google/android/gms`,
    `com/google/android/play`, `com/android/billingclient` or `com/google/firebase`.

  The CI job `android-build (fdroid)` (`.github/workflows/platform.yml`) runs all three on every pull request.

## Building it

On a copy without `.git` (the script refuses to change a git checkout unless you pass `--in-place`, e.g. in a
disposable CI checkout or on F-Droid's build server):

```bash
python3 scripts/fdroid_prepare.py <copy>          # removes the Play-only packages from <copy>/pubspec.yaml, checks
cd <copy>
flutter pub get
python3 scripts/fdroid_prepare.py . --check       # the closure, and pubspec.lock without the listed packages
python3 scripts/fetch_assets.py                   # the own voices, the cut-out and image check models (not in git)
flutter build apk --release --flavor fdroid -t lib/main_fdroid.dart
python3 scripts/check_fdroid_apk.py build/app/outputs/flutter-apk/app-fdroid-release.apk
python3 scripts/check_release_bundle.py --fdroid build/app/outputs/flutter-apk/app-fdroid-release.apk  # a missing model is only a note
python3 scripts/check_app_size.py --store fdroid build/app/outputs/flutter-apk/app-fdroid-release.apk  # the table, no mark
```

## Open before a submission

- The F-Droid metadata texts come with plan privacy-and-store-texts; the submission is the owner's step after the beta.
- ONNX Runtime (the own voices, the cut-out model and the image check's model) ships prebuilt native libraries, which F-Droid may not accept: a
  follow-up builds it from source for this flavour or leaves the features out
  ([ADR-0021](../docs/architecture/adr/0021-spoken-lines-clips-voice-packs.md),
  [ADR-0025](../docs/architecture/adr/0025-cut-assist-on-device-model.md)).
- `scripts/fetch_assets.py` downloads the voices and the two models at build time (about 155 MB, the same half-precision
  files as the store builds, [ADR-0045](../docs/architecture/adr/0045-models-come-with-the-app.md)); F-Droid's recipe has to allow that
  or bundle them another way. A build without the image check's model still shares: an export goes on with the note
  that the pictures could not be checked, an online upload is blocked (plan image-check).
