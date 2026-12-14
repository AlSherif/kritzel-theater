# Evaluations

Research and measured spikes that prepare an owner decision; each page holds the method, measurements, options and a
recommendation. Spike code stays on local branches, never in `main`.

* [Own neural voice on device](neural-voice.md) - Piper voices via sherpa-onnx: sound, size, speed, licences, stage sync, F-Droid; recommendation: not yet, lines as audio clips from M4 on (ADR-0010 accepted 2026-12-10); next: "Clean German neural voice".
* [Tap-to-segment model on device](tap-to-segment.md) - what local seed taps reach on the six real photos (2026-12-10: ideal 1/18; acceptable 5/18 with one tap per actor, 6/18 with background taps; against the ground truth widened to whole figures on 2026-12-11: 2/18, 3/18, 7/18) and where a learned model helps; MobileSAM, EfficientSAM, SAM 2 tiny (Apache-2.0) via ONNX Runtime, Apple Vision; size, F-Droid, bundling; owner decided (2026-12-10): a spike with MobileSAM/EfficientSAM-Ti right after the M2.5 batch, before M3.
* [Background fill](background-fill.md) - the actor remover's hole filling (Telea for thin holes, a patch-based exemplar fill for larger ones) against Telea alone on three synthetic cases and the six real photos: rubric seam / colour / pattern, times, known failures (page-filling figures, coarse blocks); owner's visual review 2026-12-11: copied texture faded (variant E).
* [Usability review with agent tooling](usability-review.md) - setup (Dart and Flutter MCP server, Marionette MCP with `marionette_flutter` as a dev dependency behind a debug entry point outside `lib/`), the flows on iPhone and iPad simulators in portrait and landscape, German and English, focus points from the M2.6 plans and a severity scale; findings filled in the review session.
