# Stored records of the drawings library

Hand-written JSON of the records the drawings library stores (plan mouths, ADR-0026): the parts record's
`result_json` and `before_json` (version 1, version 2 with an unknown field, a newer version 3) and the
description sections (a figure's version 2, version 3 with an unknown field, a newer version 4; a drawing's
version 2 and 3). Read by `test/features/drawings/library/stored_records_test.dart`. Text only, no image data.

The scan record (plan glow-tags, ADR-0026): `scan_result_*` (`result_json`) and `scan_applied_*` (`applied_json`)
at version 2 (no light words), version 3 with unknown fields on every object (the record, the drawing, a finding,
the applied record, an applied figure and its field changes) and unknown words of closed lists (a role, a size
class, a colour), and a newer version 4. Read by `test/features/drawings/library/scan_record_test.dart`.
