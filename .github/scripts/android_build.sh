#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Builds the Android app in the platform jobs (`flutter build apk <args>`, platform.yml) with as few requests to
# Maven Central as possible, which often answers parallel CI builds with HTTP 429.
# - With a restored Gradle cache it builds offline first: Gradle's offline mode, switched on by a temporary init
#   script ($GRADLE_USER_HOME/init.d), since `flutter build` passes no Gradle flags. Offline, Gradle uses only its
#   cache and never asks a repository whether a cached file is current.
# - Offline, neither Flutter nor the Android Gradle plugin installs missing SDK packages, so the NDK that Flutter
#   configures and the CMake that the plugin uses for it are installed first (both from Google, as they would be
#   during an online build).
# - If the offline build fails (the cache lacks a dependency: a cold cache or changed plugins), it builds online;
#   a failed online build is tried once more after 30 s (a download that fails even after Gradle's own retries in
#   android/gradle.properties shouldn't fail the job; a real build error fails twice).
# - OFFLINE_FIRST=false builds online at once: for a build whose dependencies are never in the restored cache
#   (android-release: the cache holds the debug builds'), where the offline try could only fail. Gradle still uses what
#   the cache has.
# Writes offline=true|false to $GITHUB_OUTPUT (true: the restored cache was complete, nothing to save) and prints
# how many files Gradle added to its dependency cache. With KEEP_OFFLINE=true the init script stays after an offline
# success, so the job's later Gradle builds of the same app stay offline too (android-test: none since it runs every
# file on the warm build's APK, APP_BINARY; one per `flutter drive` after a rollback to per-file builds).
# The app has two Android store flavours (plan build-flavours; plus `lab`, the developer story player, never built here): the arguments must name one (`--flavor play` for the device
# tests and the Play APK, `--flavor fdroid -t lib/main_fdroid.dart` for the F-Droid APK); without one Flutter would
# build both and find neither APK, so the script fails at once.
# Usage: android_build.sh <flutter build apk arguments, with --flavor>
set -uo pipefail

case " $* " in
  *" --flavor "* | *" --flavor="*) ;;
  *)
    echo "::error::android_build.sh: name the flavour (--flavor play or --flavor fdroid)"
    exit 2
    ;;
esac

gradle_home="${GRADLE_USER_HOME:-$HOME/.gradle}"
files_dir="$gradle_home/caches/modules-2/files-2.1"
init_script="$gradle_home/init.d/ci-offline.gradle"
output="${GITHUB_OUTPUT:-/dev/null}"
# The CMake version the Android Gradle plugin installs for the native build Flutter configures (seen in the build log).
cmake_version="${ANDROID_CMAKE_VERSION:-3.22.1}"
keep_offline="${KEEP_OFFLINE:-false}"
trap '[ "$keep_offline" = kept ] || rm -f "$init_script"' EXIT

count_files() {
  if [ -d "$files_dir" ]; then find "$files_dir" -type f | wc -l | tr -d ' '; else echo 0; fi
}

# Installs the SDK packages an offline build can't install itself; fails if it can't tell which or can't install.
install_sdk_packages() {
  local flutter_root ndk_version sdkmanager
  flutter_root="${FLUTTER_ROOT:-$(dirname "$(dirname "$(command -v flutter)")")}"
  ndk_version="$(sed -n 's/.*val ndkVersion: String = "\([^"]*\)".*/\1/p' \
    "$flutter_root/packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt" 2>/dev/null | head -n 1)"
  sdkmanager="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}/cmdline-tools/latest/bin/sdkmanager"
  if [ -z "$ndk_version" ] || [ ! -x "$sdkmanager" ]; then
    echo "::warning::Can't tell Flutter's NDK version or find sdkmanager; skipping the offline build"
    return 1
  fi
  echo "Installing the SDK packages ndk;$ndk_version and cmake;$cmake_version"
  "$sdkmanager" --install "ndk;$ndk_version" "cmake;$cmake_version" > "${RUNNER_TEMP:-/tmp}/sdkmanager.log" 2>&1 || {
    cat "${RUNNER_TEMP:-/tmp}/sdkmanager.log"
    echo "::warning::sdkmanager failed; skipping the offline build"
    return 1
  }
}

before="$(count_files)"
if [ "${OFFLINE_FIRST:-true}" = true ] && [ "$before" -gt 0 ] && install_sdk_packages; then
  mkdir -p "$(dirname "$init_script")"
  printf '%s\n' '// Written by .github/scripts/android_build.sh for one offline build; removed afterwards.' \
    'gradle.startParameter.offline = true' > "$init_script"
  if flutter build apk "$@"; then
    echo "offline=true" >> "$output"
    echo "::notice::Built offline from the restored Gradle cache: no repository requests"
    if [ "$keep_offline" = true ]; then
      keep_offline=kept
      echo "Gradle stays offline for this job's later builds ($init_script)"
    fi
    exit 0
  fi
  rm -f "$init_script"
  echo "::warning::The offline build failed (the Gradle cache lacks a dependency, or a build error); building online"
fi

echo "offline=false" >> "$output"
flutter build apk "$@" || {
  echo "::warning::Android build failed; retrying once in 30 s"
  sleep 30
  flutter build apk "$@"
} || exit 1
echo "::notice::Built online: Gradle added $(( $(count_files) - before )) file(s) to its dependency cache"
