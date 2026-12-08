// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../domain/scan_ports.dart';

/// Longest side of a photo handed to the scan flow, in pixels.
const double maxPhotoSide = 4096;

/// [PhotoSource] with the system camera and the system photo picker (`image_picker`). No
/// metadata is requested (`requestFullMetadata: false`), so iOS needs no full photo-library
/// access; the picker's copies are temporary files that [PickedPhoto.discard] deletes.
///
/// The picker re-encodes every photo (long side at most [maxPhotoSide], quality 95): that turns
/// HEIC photos, which the app's OpenCV build can't decode, into JPEG and bounds the memory a
/// photo needs.
final class PickerPhotoSource implements PhotoSource {
  PickerPhotoSource([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedPhoto?> takePhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      requestFullMetadata: false,
      maxWidth: maxPhotoSide,
      maxHeight: maxPhotoSide,
      imageQuality: 95,
    );
    return file == null ? null : _PickerPhoto(file);
  }

  @override
  Future<List<PickedPhoto>> pickPhotos(
      {int limit = maxPhotosPerSession}) async {
    final files = await _picker.pickMultiImage(
      limit: limit,
      requestFullMetadata: false,
      maxWidth: maxPhotoSide,
      maxHeight: maxPhotoSide,
      imageQuality: 95,
    );
    return [for (final file in files) _PickerPhoto(file)];
  }
}

final class _PickerPhoto implements PickedPhoto {
  _PickerPhoto(this._file);

  final XFile _file;

  @override
  Future<Uint8List> readBytes() => _file.readAsBytes();

  @override
  Future<void> discard() async {
    try {
      final file = File(_file.path);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Already gone or not ours to delete (the picker may hand out a read-only original).
    }
  }
}
