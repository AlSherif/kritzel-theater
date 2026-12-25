// SPDX-License-Identifier: AGPL-3.0-or-later

// Every picture the app sends to the AI carries no camera metadata (owner, 2026-12-21: "we should
// always make sure to clean the images we send from any extra metadata, related to device,
// location etc."; plan privacy-and-store-texts, T1). The three encoders that make what is sent
// (the straightened sheet, the AI's copy of a picture or sprite, a stage set's contact sheet) are
// fed a JPEG with EXIF (device model, GPS) and XMP; their output carries neither. The gateway
// refuses an image that still does (test/features/ai_access/consent_policy_test.dart).

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/image_metadata.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/imaging/opencv_ai_image.dart';
import 'package:kritzel_theater/features/drawings/rendering/data/imaging/opencv_contact_sheet.dart';
import 'package:kritzel_theater/features/drawings/scanning/data/imaging/opencv_paper.dart';
import 'package:kritzel_theater/features/drawings/scanning/domain/paper_corners.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../support/metadata_jpeg.dart';

/// A camera photo: a light sheet on a dark table with a stroke, as a JPEG with the camera's EXIF
/// and XMP.
Uint8List _cameraPhoto({int width = 800, int height = 600}) {
  final mat = cv.Mat.fromScalar(
      height, width, cv.MatType.CV_8UC3, cv.Scalar(40, 50, 60));
  cv.rectangle(mat, cv.Rect(100, 80, width - 200, height - 160),
      cv.Scalar(235, 240, 245),
      thickness: -1);
  cv.line(mat, cv.Point(200, 200), cv.Point(500, 350), cv.Scalar(20, 20, 180),
      thickness: 8);
  final (ok, jpeg) = cv.imencode('.jpg', mat);
  mat.dispose();
  expect(ok, isTrue);
  return withCameraMetadata(jpeg);
}

/// Whether the text [needle] appears anywhere in [bytes] (a leak outside a segment, too).
bool _contains(Uint8List bytes, String needle) {
  final n = latin1.encode(needle);
  outer:
  for (var i = 0; i + n.length <= bytes.length; i++) {
    for (var j = 0; j < n.length; j++) {
      if (bytes[i + j] != n[j]) continue outer;
    }
    return true;
  }
  return false;
}

void _expectClean(Uint8List out, String what) {
  expect(out[0] == 0xFF && out[1] == 0xD8, isTrue, reason: '$what is a JPEG');
  expect(imageMetadataOf(out), isEmpty, reason: '$what carries metadata');
  expect(_contains(out, 'Exif\u0000\u0000'), isFalse, reason: what);
  expect(_contains(out, 'http://ns.adobe.com/xap/1.0/'), isFalse, reason: what);
  expect(_contains(out, exifModel), isFalse, reason: what);
  expect(_contains(out, xmpCreatorTool), isFalse, reason: what);
}

void main() {
  test('the camera photo itself carries EXIF and XMP: the check would catch it',
      () {
    final photo = _cameraPhoto();
    expect(imageMetadataOf(photo), {ImageMetadata.exif, ImageMetadata.xmp});
    expect(_contains(photo, exifModel), isTrue);
    // OpenCV still reads it, so the encoders below really decode it.
    final mat = cv.imdecode(photo, cv.IMREAD_COLOR);
    expect(mat.cols, 800);
    mat.dispose();
  });

  test('a photo passed through unchanged would fail the check', () {
    final photo = _cameraPhoto();
    expect(() => _expectClean(photo, 'the unchanged photo'),
        throwsA(isA<TestFailure>()));
  });

  test('straightenSync (drawings/scanning) drops EXIF and XMP', () {
    final sheet = straightenSync(
        _cameraPhoto(),
        const PaperCorners(PaperPoint(100, 80), PaperPoint(700, 80),
            PaperPoint(700, 520), PaperPoint(100, 520)));
    _expectClean(sheet, 'the straightened sheet');
  });

  test('aiImageSync (drawings/ai_scan) drops EXIF and XMP, also on white', () {
    _expectClean(aiImageSync(_cameraPhoto(), maxLongSide: 1280),
        'the AI copy (not scaled)');
    _expectClean(aiImageSync(_cameraPhoto(), maxLongSide: 400),
        'the AI copy (scaled down)');
    _expectClean(aiImageSync(_cameraPhoto(), maxLongSide: 1280, onWhite: true),
        'the AI copy on white');
  });

  test('contactSheetSync (drawings/rendering) drops EXIF and XMP', () {
    _expectClean(
        contactSheetSync([
          _cameraPhoto(width: 1024, height: 576),
          _cameraPhoto(width: 1024, height: 576),
        ]),
        'the contact sheet');
  });
}
