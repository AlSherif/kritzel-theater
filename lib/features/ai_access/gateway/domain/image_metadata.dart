// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert' show ascii, latin1;
import 'dart:typed_data';

/// Metadata an image file can carry beside its pixels: the camera's EXIF block (device model,
/// time, GPS position), an XMP packet, a Photoshop/IPTC block. The app re-encodes every image it
/// sends without any of these (plan privacy-and-store-texts; the privacy policy promises it), and
/// the gateway refuses an image that still carries one ([checkRequestLimits]).
enum ImageMetadata { exif, xmp, iptc }

const _xmpSignature = 'http://ns.adobe.com/xap/1.0/\u0000';
const _xmpExtensionSignature = 'http://ns.adobe.com/xmp/extension/\u0000';
const _xmpPngKeyword = 'XML:com.adobe.xmp';

/// The metadata blocks [bytes] carry, read from a JPEG's segments before its image data or a
/// PNG's chunks; empty for other formats and for bytes that aren't a readable file (the decoder
/// rejects those later). Never scans the compressed pixels, so a pattern there can't match.
Set<ImageMetadata> imageMetadataOf(Uint8List bytes) {
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
    return _jpegMetadata(bytes);
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return _pngMetadata(bytes);
  }
  return const {};
}

Set<ImageMetadata> _jpegMetadata(Uint8List bytes) {
  final found = <ImageMetadata>{};
  var i = 2;
  while (i + 4 <= bytes.length) {
    if (bytes[i] != 0xFF) break;
    final marker = bytes[i + 1];
    if (marker == 0xFF) {
      i++; // fill byte
      continue;
    }
    // Markers without a length: TEM, RSTn, SOI, EOI.
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD8)) {
      i += 2;
      continue;
    }
    // The end, or the image data starts: no metadata segment follows.
    if (marker == 0xD9 || marker == 0xDA) break;
    final length = (bytes[i + 2] << 8) | bytes[i + 3];
    if (length < 2 || i + 2 + length > bytes.length) break;
    final payload = Uint8List.sublistView(bytes, i + 4, i + 2 + length);
    if (marker == 0xE1) {
      if (_startsWith(payload, 'Exif\u0000')) found.add(ImageMetadata.exif);
      if (_startsWith(payload, _xmpSignature) ||
          _startsWith(payload, _xmpExtensionSignature)) {
        found.add(ImageMetadata.xmp);
      }
    } else if (marker == 0xED && _startsWith(payload, 'Photoshop 3.0')) {
      found.add(ImageMetadata.iptc);
    }
    i += 2 + length;
  }
  return found;
}

Set<ImageMetadata> _pngMetadata(Uint8List bytes) {
  final found = <ImageMetadata>{};
  var i = 8;
  while (i + 8 <= bytes.length) {
    final length = (bytes[i] << 24) |
        (bytes[i + 1] << 16) |
        (bytes[i + 2] << 8) |
        bytes[i + 3];
    final type = ascii.decode(Uint8List.sublistView(bytes, i + 4, i + 8),
        allowInvalid: true);
    final end = i + 12 + length;
    if (length < 0 || end > bytes.length) break;
    final data = Uint8List.sublistView(bytes, i + 8, i + 8 + length);
    switch (type) {
      case 'eXIf':
        found.add(ImageMetadata.exif);
      case 'iTXt' when _startsWith(data, '$_xmpPngKeyword\u0000'):
        found.add(ImageMetadata.xmp);
      case 'zTXt' || 'tEXt'
          when _startsWith(data, 'Raw profile type exif\u0000') ||
              _startsWith(data, 'Raw profile type APP1\u0000'):
        found.add(ImageMetadata.exif);
      case 'IEND':
        return found;
    }
    i = end;
  }
  return found;
}

bool _startsWith(Uint8List data, String prefix) {
  final p = latin1.encode(prefix);
  if (data.length < p.length) return false;
  for (var i = 0; i < p.length; i++) {
    if (data[i] != p[i]) return false;
  }
  return true;
}
