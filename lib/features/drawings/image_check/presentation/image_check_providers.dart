// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/onnx_picture_scorer.dart';
import '../domain/check_pictures_use_case.dart';
import '../domain/picture_check.dart';

/// The ways of checking pictures on this device (plan image-check): step 1 has the model with the
/// threshold of [ImageCheckRules]. A build without the model's file has a checker that is never
/// available. Widget tests override it with fakes.
final pictureCheckersProvider = Provider<List<PictureChecker>>(
    (ref) => [ScoreChecker(OnnxPictureScorer())]);

/// The use case "check the pictures about to be shared", only for the export and the upload.
final checkPicturesProvider = Provider<CheckPictures>(
    (ref) => CheckPictures(ref.watch(pictureCheckersProvider)));
