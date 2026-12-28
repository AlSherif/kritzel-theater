// SPDX-License-Identifier: AGPL-3.0-or-later

// A few of the look check's icons and its four logos, one form per audience preset, for the
// developer gallery, the bench and the painter's goldens (plan media-painter, T5). They are the
// project's own drawings (design round 4, `kz/icons_data.dart` on the local branch
// `spike/look-check`), in the icon path format `lib/features/themes/media/domain/
// icon_path_format.dart` reads. The app's icon files (`assets/themes/icons/`) come with plan
// theme-components; this harness file is not shipped.

/// Icon path data by preset id, then by name.
// dart format off
const sampleIcons = <String, Map<String, String>>{
  'little': {
    'play':
        'f1 M14 9 C12 8 10 10 10 12 L10 36 C10 38 12 40 14 39 L38 27 C41 25.5 41 22.5 38 21 Z',
    'create':
        'f3 M6 12 C12 9 19 10 24 13 C29 10 36 9 42 12 L42 36 C36 33 29 34 24 37 C19 34 12 33 6 36 Z;f2 M24 14 L26.6 20.5 L33.5 21 L28.2 25.4 L30 32.2 L24 28.4 L18 32.2 L19.8 25.4 L14.5 21 L21.4 20.5 Z',
    'library':
        'f7 M8 24 L40 24 L38 39 L10 39 Z;f1 M8 23 C8 13 14 9 24 9 C34 9 40 13 40 23 Z;f2 @r 20.5 20 7 8 1.5',
    'scan':
        'f3 M8 16 C8 14 10 13 12 13 L17 13 L19 9 L29 9 L31 13 L36 13 C38 13 40 14 40 16 L40 34 C40 36 38 37 36 37 L12 37 C10 37 8 36 8 34 Z;f2 @c 24 25 7.5;f0 @c 24 25 3.2',
    'figures':
        'f1 @c 15 13 5.5;f1 M8.5 39 C8.5 28 11 21.5 15 21.5 C19 21.5 21.5 28 21.5 39 Z;f3 @c 33 15 5;f3 M27 39 C27 29.5 29.5 23.5 33 23.5 C36.5 23.5 39 29.5 39 39 Z;s0x1w2 M20.5 29 C22.5 32 26 32 28 30',
    'settings':
        'f3 @c 24 10 6.5;f3 @c 36 17 6.5;f3 @c 36 31 6.5;f3 @c 24 38 6.5;f3 @c 12 31 6.5;f3 @c 12 17 6.5;f3 @c 24 24 10;f2 @c 24 24 5',
    'logo':
        'f2 @e 24 27 15 14;f2 M12 17 L10 8 L19 13 Z;f2 M36 17 L38 8 L29 13 Z;f6 @c 18 24 5.5;f6 @c 30 24 5.5;f0 @c 19 25 2.4;f0 @c 29 25 2.4;f1 M24 28 L27.5 33 L20.5 33 Z',
  },
  'kids': {
    'play':
        'f1s0 M5 5 L43 5 L43 10 L5 10 Z;f1s0 M6 10 L20 10 C20 20 15 29 7 37 L6 37 Z;f1s0 M42 10 L28 10 C28 20 33 29 41 37 L42 37 Z;f2s0 M19 19 L33 27 L19 35 Z;s0 M4 41 L44 41',
    'create':
        'f3s0 M38 6 C28 8 18 18 14 30 L18 34 C30 30 40 20 38 6 Z;s0 M14 30 L8 40;s0 M31 13 C26 19 22 25 16 32;f2s0 M36 29 L37.9 33.6 L42.8 34 L39 37.2 L40.2 42 L36 39.4 L31.8 42 L33 37.2 L29.2 34 L34.1 33.6 Z',
    'library':
        'f1s0 @r 8 10 8 30 1;f3s0 @r 17 14 7 26 1;f4s0 M27 13 L35 10.5 L43 38 L35 40 Z;s0 M5 40.5 L45 40.5;s0 M10 16 L14 16;s0 M19 20 L22 20',
    'scan':
        'f3s0 @r 6 14 36 24 4;f6s0 @c 24 26 8;f3s0 @c 24 26 3.5;f1s0 @r 11 9 9 5 1.5;f2s0 M38 3 L39.6 7.4 L44 9 L39.6 10.6 L38 15 L36.4 10.6 L32 9 L36.4 7.4 Z',
    'figures':
        'f7s0 M24 6 C33 6 38 13 38 24 C38 35 33 42 24 42 C15 42 10 35 10 24 C10 13 15 6 24 6 Z;f7s0 M12 13 L11 4 L19 8 Z;f7s0 M36 13 L37 4 L29 8 Z;f2 M17 31 C19 28 29 28 31 31 C31 37 28 40 24 40 C20 40 17 37 17 31 Z;f6s0 @c 18.5 20 5.5;f6s0 @c 29.5 20 5.5;f0 @c 19 20.5 2;f0 @c 29 20.5 2;f5s0 M24 23 L26.5 28 L21.5 28 Z;s0 M13 27 C12 31 13 35 16 38;s0 M35 27 C36 31 35 35 32 38',
    'settings': 'f5s0 @g 24 24 17 12 8;f6s0 @c 24 24 5',
    'logo':
        's7m1w2 M24 33 L23.5 47;f7s0 M24.0 4.7 C31.0 4.7 34.9 10.1 34.9 18.7 C34.9 27.3 31.0 32.8 24.0 32.8 C17.0 32.8 13.1 27.3 13.1 18.7 C13.1 10.1 17.0 4.7 24.0 4.7 Z;f7s0 M14.7 10.1 L13.9 3.1 L20.1 6.2 Z;f7s0 M33.4 10.1 L34.2 3.1 L27.9 6.2 Z;f2 M18.6 24.2 C20.1 21.8 27.9 21.8 29.5 24.2 C29.5 28.9 27.1 31.2 24.0 31.2 C20.9 31.2 18.6 28.9 18.6 24.2 Z;f6s0 M24.0 15.6 C24.0 18.0 22.1 19.9 19.7 19.9 C17.4 19.9 15.4 18.0 15.4 15.6 C15.4 13.2 17.4 11.3 19.7 11.3 C22.1 11.3 24.0 13.2 24.0 15.6 Z;f6s0 M32.6 15.6 C32.6 18.0 30.7 19.9 28.3 19.9 C25.9 19.9 24.0 18.0 24.0 15.6 C24.0 13.2 25.9 11.3 28.3 11.3 C30.7 11.3 32.6 13.2 32.6 15.6 Z;f0 M21.7 16.0 C21.7 16.9 21.0 17.6 20.1 17.6 C19.3 17.6 18.6 16.9 18.6 16.0 C18.6 15.1 19.3 14.4 20.1 14.4 C21.0 14.4 21.7 15.1 21.7 16.0 Z;f0 M29.5 16.0 C29.5 16.9 28.8 17.6 27.9 17.6 C27.1 17.6 26.4 16.9 26.4 16.0 C26.4 15.1 27.1 14.4 27.9 14.4 C28.8 14.4 29.5 15.1 29.5 16.0 Z;f5s0 M24.0 17.9 L26.0 21.8 L22.1 21.8 Z;s0 M15.4 21.1 C14.7 24.2 15.4 27.3 17.8 29.6;s0 M32.6 21.1 C33.4 24.2 32.6 27.3 30.3 29.6;f2s0 M40 3 L41.3 6.2 L44.7 6.5 L42.1 8.7 L42.9 12 L40 10.2 L37.1 12 L37.9 8.7 L35.3 6.5 L38.7 6.2 Z',
  },
  'teens': {
    'play':
        's0w2 M16 8 L40 24 L16 40 Z;s1 M4 16 L11 16;s1 M2 24 L10 24;s1 M4 32 L11 32',
    'create':
        's0w2 M16 18 L32 18 L32 42 L16 42 Z;s0 M19 18 L19 13 L29 13 L29 18;s1w2 M22 13 L22 8 L27 8 L27 13;s2 M31 6 L36 3;s2 M32 9 L38 9;s2 M31 12 L36 15;s1 M16 26 L32 26',
    'library':
        's0w2 M6 8 L20 8 L20 22 L6 22 Z;s3w2 M26 8 L42 8 L42 22 L26 22 Z;s1w2 M6 28 L20 28 L20 42 L6 42 Z;s0w2 M27 30 L41 27 L43 40 L29 43 Z',
    'scan':
        's0w2 M6 16 L6 6 L16 6;s0w2 M32 6 L42 6 L42 16;s0w2 M42 32 L42 42 L32 42;s0w2 M16 42 L6 42 L6 32;s2w2 M27 12 L18 26 L25 26 L21 37 L31 21 L24 21 Z',
    'figures':
        's0w2 M4 18 C12 12 18 14 24 18 C30 14 36 12 44 18 C44 28 38 34 32 33 C28 32.5 26 29 24 27 C22 29 20 32.5 16 33 C10 34 4 28 4 18 Z;s1w2 M11 22 L19 21 L17 26 L12 26 Z;s1w2 M37 22 L29 21 L31 26 L36 26 Z;s2 M2 12 L6 8;s2 M46 12 L42 8',
    'settings':
        's0w2 M6 12 L42 12;s0w2 M6 24 L42 24;s0w2 M6 36 L42 36;s1w3 @c 30 12 4;s2w3 @c 15 24 4;s3w3 @c 34 36 4',
    'logo':
        's0w3 M6 36 L4 12 L15 24 L24 6 L33 24 L44 12 L42 36 Z;s1w2 M6 42 L42 42;s2w2 M26 16 L20 26 L25 26 L22 34 L29 23 L24 23 Z',
  },
  'grown': {
    'play': 's0 @c 24 24 19;f1s0 M19 14 L35 24 L19 34 Z',
    'create':
        'f1s0 M24 4 C30 12 34 20 34 26 L28 36 L20 36 L14 26 C14 20 18 12 24 4 Z;s0 M24 14 L24 28;s0 @c 24 29 1.6;s0 M19 36 L18 43 L30 43 L29 36',
    'library':
        's0 M6 6 L42 6 L42 42 L6 42 Z;s0 M6 24 L42 24;s0 M11 9 L11 24;s0 M16 9 L16 24;f1s0 M19 11 L24 11 L24 24 L19 24 Z;s0 M28 24 L33 10 L37 11.5 L33 24;s0 M10 27 L10 42;f1s0 M13 29 L19 29 L19 42 L13 42 Z;s0 M23 27 L23 42;s0 M28 30 L28 42;s0 M30 36 L42 36',
    'scan':
        's0 M14 6 L30 6 L36 12 L36 42 L14 42 Z;s0 M30 6 L30 12 L36 12;s0 M18 18 L32 18;s0 M18 30 L32 30;s0 M18 35 L27 35;s0w2 M6 14 L6 6 L11 6;s0w2 M42 34 L42 42 L37 42;f1 M4 23 L44 23 L44 25.5 L4 25.5 Z',
    'figures':
        's0 @e 24 8 4 5;s0 M24 13 L24 16;f1s0 M17 16 L31 16 L28 29 L20 29 Z;s0 M17 17 L11 25 L14 33;s0 M31 17 L37 24 L33 31;s0 M21 29 L19 37 L21 45;s0 M27 29 L30 37 L28 45;s0 @c 11 25 1.2;s0 @c 37 24 1.2;s0 @c 19 37 1.2;s0 @c 30 37 1.2',
    'settings': 's0 @g 24 24 19 15 10;s0 @c 24 24 6',
    'logo':
        's0w2 M24 1.5 L21.6 8;s0w2 M24 1.5 L26.4 8;s0 M13 8 L35 8 L35 34 L13 34 Z;f1s0 M13 8 L35 8 L35 12.5 L13 12.5 Z;f1s0 M15.5 15.5 L21.5 15.5 C21 21 19 25.5 15.5 28.5 Z;s0w2 M22.5 27 C24 19 26 30 28 22.5 C29.3 18.5 30.8 25 32.5 21;s0w2 M2 36.5 L46 36.5;s0 M3.5 36.5 L3.5 23 L10.5 36.5;f1s0 M40.5 36.5 L40.5 20 L44.5 20 L44.5 36.5 Z;s0 M40.5 20 L42.5 14.5 L44.5 20;f0 M42.5 14.5 L41.8 16.6 L43.2 16.6 Z;s0w2 M11.5 37 L7.5 47;s0w2 M36.5 37 L40.5 47;s0 M24 37 L24 45',
  },
};
// dart format on

/// The colours each form's parts pick from (ARGB), by preset id: index 0 is the line colour.
const sampleIconPalettes = <String, List<int>>{
  'little': [
    0xFF33264D, 0xFFE8452C, 0xFFF7B500, 0xFF2F7FD1, //
    0xFF3AA655, 0xFFF27AA0, 0xFFFFFAF0, 0xFFA8683A,
  ],
  'kids': [
    0xFF3D3350, 0xFFD9432F, 0xFFF2B21B, 0xFF2F7FD1, //
    0xFF3F9B52, 0xFFEE7D2B, 0xFF8A57B8, 0xFF9A6A43,
  ],
  'teens': [0xFF39FFB0, 0xFFFF3DF0, 0xFFFFE14A, 0xFF3FD0FF],
  'grown': [0xFF2F2F33, 0xFF4A4A50, 0xFF8A8A90],
};

/// The colour of loose lines in the kids' coloured pencil (design system section 4: blue).
const sampleLooseLine = 0xFF3B4BB0;

/// The icons shown in the gallery, in order (every form has them, and a `logo`).
const sampleIconNames = [
  'play',
  'create',
  'library',
  'scan',
  'figures',
  'settings'
];
