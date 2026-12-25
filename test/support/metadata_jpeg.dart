// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:typed_data';

/// A camera's metadata put into a JPEG (plan privacy-and-store-texts, T1): an APP1 EXIF segment
/// with the device's make and model and a GPS position (Berlin), and an APP1 XMP packet with a
/// creator tool and a GPS position, both right after the SOI marker, as phones write them.

/// The device model the EXIF block names.
const exifModel = 'KritzelPhone 9 Pro';

/// A text the XMP packet carries.
const xmpCreatorTool = 'KritzelCamera 1.0';

/// [jpeg] with [withExif] and [withXmp] segments inserted after its SOI marker.
Uint8List withCameraMetadata(Uint8List jpeg,
    {bool withExif = true, bool withXmp = true}) {
  if (jpeg.length < 2 || jpeg[0] != 0xFF || jpeg[1] != 0xD8) {
    throw ArgumentError('not a JPEG');
  }
  return Uint8List.fromList([
    0xFF,
    0xD8,
    if (withExif) ..._segment(0xE1, exifPayload()),
    if (withXmp) ..._segment(0xE1, xmpPayload()),
    ...jpeg.sublist(2),
  ]);
}

/// The smallest stream the gateway reads as a JPEG with metadata: SOI, the segments, then the
/// start of the image data (no pixels; the gateway refuses it before any decoder).
Uint8List bareJpegWithMetadata({bool withExif = true, bool withXmp = true}) =>
    withCameraMetadata(
        Uint8List.fromList(
            [0xFF, 0xD8, 0xFF, 0xDA, 0x00, 0x02, 0x00, 0xFF, 0xD9]),
        withExif: withExif,
        withXmp: withXmp);

List<int> _segment(int marker, List<int> payload) {
  final length = payload.length + 2;
  return [0xFF, marker, length >> 8, length & 0xFF, ...payload];
}

/// "Exif\0\0" and a big-endian TIFF block: IFD0 with Make, Model and the GPS IFD pointer; the GPS
/// IFD with latitude 52° 31' N and longitude 13° 24' E.
List<int> exifPayload() {
  final b = BytesBuilder();
  void u16(int v) => b.add([v >> 8 & 0xFF, v & 0xFF]);
  void u32(int v) =>
      b.add([v >> 24 & 0xFF, v >> 16 & 0xFF, v >> 8 & 0xFF, v & 0xFF]);
  final make = [...ascii.encode('Kritzel'), 0];
  final model = [...ascii.encode(exifModel), 0];
  // Offsets from the TIFF header's start.
  const ifd0 = 8;
  const ifd0Entries = 3;
  const ifd0Size = 2 + ifd0Entries * 12 + 4;
  const makeAt = ifd0 + ifd0Size;
  final modelAt = makeAt + make.length;
  final gpsAt = modelAt + model.length;
  const gpsEntries = 4;
  const gpsSize = 2 + gpsEntries * 12 + 4;
  final latAt = gpsAt + gpsSize;
  final lonAt = latAt + 24;

  b.add(ascii.encode('Exif'));
  b.add([0, 0]);
  b.add(ascii.encode('MM'));
  u16(42);
  u32(ifd0);
  u16(ifd0Entries);
  // Make (0x010F), ASCII.
  u16(0x010F);
  u16(2);
  u32(make.length);
  u32(makeAt);
  // Model (0x0110), ASCII.
  u16(0x0110);
  u16(2);
  u32(model.length);
  u32(modelAt);
  // GPSInfo IFD pointer (0x8825), LONG.
  u16(0x8825);
  u16(4);
  u32(1);
  u32(gpsAt);
  u32(0); // no next IFD
  b.add(make);
  b.add(model);
  u16(gpsEntries);
  // GPSLatitudeRef 'N'.
  u16(0x0001);
  u16(2);
  u32(2);
  b.add([0x4E, 0, 0, 0]);
  // GPSLatitude, 3 RATIONAL.
  u16(0x0002);
  u16(5);
  u32(3);
  u32(latAt);
  // GPSLongitudeRef 'E'.
  u16(0x0003);
  u16(2);
  u32(2);
  b.add([0x45, 0, 0, 0]);
  // GPSLongitude, 3 RATIONAL.
  u16(0x0004);
  u16(5);
  u32(3);
  u32(lonAt);
  u32(0);
  for (final (deg, min) in [(52, 31), (13, 24)]) {
    u32(deg);
    u32(1);
    u32(min);
    u32(1);
    u32(0);
    u32(1);
  }
  return b.takeBytes();
}

/// "http://ns.adobe.com/xap/1.0/\0" and an XMP packet with a creator tool and a GPS position.
List<int> xmpPayload() => [
      ...latin1.encode('http://ns.adobe.com/xap/1.0/\u0000'),
      ...utf8.encode('<?xpacket begin="﻿" id="W5M0MpCehiHzreSzNTczkc9d"?>'
          '<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF '
          'xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">'
          '<rdf:Description xmlns:xmp="http://ns.adobe.com/xap/1.0/" '
          'xmlns:exif="http://ns.adobe.com/exif/1.0/" '
          'xmp:CreatorTool="$xmpCreatorTool" exif:GPSLatitude="52,31N" '
          'exif:GPSLongitude="13,24E"/></rdf:RDF></x:xmpmeta>'
          '<?xpacket end="w"?>'),
    ];
