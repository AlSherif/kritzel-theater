plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.kritzeltheater.kritzel_theater"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.kritzeltheater.kritzel_theater"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // The launcher label (AndroidManifest.xml); the developer lab below has its own.
        manifestPlaceholders["appLabel"] = "kritzel_theater"
    }

    // Two store builds (plan build-flavours, ADR-0027 decision 6): `play` (Google Play) and `fdroid`
    // (F-Droid), with the same application id (F-Droid signs with its own key, so the two never
    // install over each other). Google's proprietary libraries (Play Integrity, Play Billing) may
    // only be `playImplementation(...)` dependencies, and Play-only Kotlin code only sits in
    // src/play/; `fdroid` adds only an empty FlavourChannels (src/fdroid/). The F-Droid build compiles lib/main_fdroid.dart from a tree
    // prepared by scripts/fdroid_prepare.py (fdroid/README.md); CI checks its APK's classes.
    flavorDimensions += "store"
    productFlavors {
        create("play") {
            dimension = "store"
        }
        create("fdroid") {
            dimension = "store"
        }
        // The developer story player and its labs (tool/story_player_main.dart; owner, 2026-12-25): never a store
        // build. Its own application id (app.kritzeltheater.kritzel_theater.lab) and label install it beside the
        // app instead of over it; built with `--flavor lab -t tool/story_player_main.dart` (scripts/dev_build.py
        // lab). Like `fdroid` it carries no Google library of its own (no `labImplementation`, an empty
        // FlavourChannels in src/lab/), and it has no release variant (see androidComponents below).
        create("lab") {
            dimension = "store"
            applicationIdSuffix = ".lab"
            manifestPlaceholders["appLabel"] = "Kritzel Lab"
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            // Keep rules for classes that native code finds by name (ONNX Runtime).
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

// The lab is debug and profile only (the player refuses release builds too): no labRelease variant, so
// `flutter build apk|appbundle --release --flavor lab` fails at once.
androidComponents {
    beforeVariants(selector().withFlavor("store" to "lab").withBuildType("release")) { it.enable = false }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Play Integrity for Kritzel AI (plan kritzel-ai-provider): Google's proprietary SDK, Play build only
    // (owner's exception, CLAUDE.md "Hard rules"; ADR-0027 decision 6).
    "playImplementation"("com.google.android.play:integrity:1.7.0")
}
