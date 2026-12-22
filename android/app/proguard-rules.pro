# SPDX-License-Identifier: AGPL-3.0-or-later
#
# R8 keep rules for the release build (wired in build.gradle.kts).
#
# ONNX Runtime (flutter_onnxruntime: the own voices and the cut-out model) looks up its Java
# classes, fields and methods by name from native code through JNI. R8 renamed or removed them in
# release builds, so the app closed at start with "JNI DETECTED ERROR ... java_class == null" in
# ai.onnxruntime.OrtSession.run.
-keep class ai.onnxruntime.** { *; }
