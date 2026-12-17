// SPDX-License-Identifier: AGPL-3.0-or-later

/// The data entry of `library`: the OpenCV helpers the other parts' adapters share (only their
/// `data/` may import it; `scripts/check_boundaries.py`). See docs/modules/drawings.md.
library;

export 'data/imaging/ink_map.dart' show inkMap;
export 'data/imaging/opencv_memory.dart'
    show
        bytesOf,
        floatsOf,
        int32sOf,
        matFromBytes,
        matFromInt32s,
        MatScope,
        withMats;
export 'data/imaging/opencv_metadata.dart' show measureCut, sheetOf;
export 'data/imaging/outline_relief.dart'
    show distancePeaks, outlineMap, outlineRelief, paperLevelOf;
