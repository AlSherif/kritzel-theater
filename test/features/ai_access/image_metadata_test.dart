// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/image_metadata.dart';

import '../../support/metadata_jpeg.dart';

/// The gateway's metadata check (plan privacy-and-store-texts, T1) reads a JPEG's segments and a
/// PNG's chunks, never the pixels.
void main() {
  final plainJpeg = Uint8List.fromList(
      [0xFF, 0xD8, 0xFF, 0xDA, 0x00, 0x02, 0x00, 0xFF, 0xD9]);

  test('JPEG: EXIF, XMP, IPTC found; a plain one and other bytes are clean',
      () {
    expect(imageMetadataOf(plainJpeg), isEmpty);
    expect(imageMetadataOf(bareJpegWithMetadata()),
        {ImageMetadata.exif, ImageMetadata.xmp});
    expect(imageMetadataOf(bareJpegWithMetadata(withXmp: false)),
        {ImageMetadata.exif});
    final photoshop = [...latin1.encode('Photoshop 3.0\u0000'), 1, 2, 3];
    final iptc = Uint8List.fromList([
      0xFF,
      0xD8,
      0xFF,
      0xED,
      0,
      photoshop.length + 2,
      ...photoshop,
      ...plainJpeg.sublist(2),
    ]);
    expect(imageMetadataOf(iptc), {ImageMetadata.iptc});
    expect(imageMetadataOf(Uint8List(16)), isEmpty);
    expect(imageMetadataOf(Uint8List(0)), isEmpty);
  });

  test('JPEG: a pattern inside the image data is not read as metadata', () {
    final afterScan = Uint8List.fromList([
      ...plainJpeg.sublist(0, 7),
      0xFF,
      0xE1,
      0x00,
      0x08,
      ...latin1.encode('Exif\u0000\u0000'),
      0xFF,
      0xD9,
    ]);
    expect(imageMetadataOf(afterScan), isEmpty);
  });

  test('PNG: eXIf and an XMP iTXt chunk found; a plain one is clean', () {
    List<int> chunk(String type, List<int> data) => [
          data.length >> 24 & 0xFF, data.length >> 16 & 0xFF,
          data.length >> 8 & 0xFF, data.length & 0xFF,
          ...ascii.encode(type), ...data, 0, 0, 0, 0, // CRC not checked
        ];
    Uint8List png(List<List<int>> chunks) => Uint8List.fromList([
          0x89,
          0x50,
          0x4E,
          0x47,
          0x0D,
          0x0A,
          0x1A,
          0x0A,
          ...chunk('IHDR', List.filled(13, 0)),
          for (final c in chunks) ...c,
          ...chunk('IEND', const []),
        ]);
    expect(imageMetadataOf(png(const [])), isEmpty);
    expect(imageMetadataOf(png([chunk('eXIf', exifPayload().sublist(6))])),
        {ImageMetadata.exif});
    expect(
        imageMetadataOf(png([
          chunk(
              'iTXt', [...latin1.encode('XML:com.adobe.xmp\u0000'), 0, 0, 0, 0])
        ])),
        {ImageMetadata.xmp});
    expect(
        imageMetadataOf(png([
          chunk('tEXt', [...latin1.encode('Comment\u0000'), 65])
        ])),
        isEmpty);
  });
}
