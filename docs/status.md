# Implementation and validation status

Snapshot: 2026-10-26 (multipage update). **Not release-accepted.** The app now implements the multipage scan → edit → PDF → save/share flow on top of the M0/M1 foundation. Milestones are not marked complete merely because their source compiles or unit tests pass; the M1 detector gate still fails and nothing has run on a physical device.

## Implemented

- Flutter Android/iOS hosts, exact Dart dependency baseline and lockfile, SDK/source bootstrap with checksums, generated Pigeon contracts, import-boundary checks and CI definitions.
- Immutable quadrilaterals, versioned recipes, page revisions, document ordering/100-page invariants and export-option domain types.
- Native CameraX/AVFoundation camera source, preview textures, manual capture, focus/torch and bounded native analysis workers. Pixel buffers do not cross Dart channels.
- Native platform codecs with input/allocation limits, C++/OpenCV perspective correction, rotation, conservative presets, controlled shadow correction, cancellation and source immutability.
- Multipage capture: the camera stays open, each shot is added durably, background rendering pauses while the camera is open. Multi-image import bounded by the 100-page limit.
- Single recoverable draft with original-relative paths, atomic writes and launch reconciliation (ADR 0002, no library). Page delete with undo, drag reorder, explicit discard.
- Document editor: swipeable pages, toolbar (edges, rotate, style sheet, compare, delete), "edges are correct" review action, style applied to all pages, reorderable thumbnail strip, per-page render failure/retry.
- Streaming PDF writer (DCTDecode, isolate, `.part` + rename), Document/A4/Letter placement, Compact/Balanced/High profiles, cancellable export with progress, unreviewed-edge warning.
- Native "save as" (`saveDocument` Pigeon method): Android Storage Access Framework, iOS document picker export. Share via share_plus.
- Corner magnifier, accessible corner actions, monochrome themes and Italian/English.
- Release backup exclusions and scoped camera/picker setup. Native notices bundled and visible through the standard license page.
- Real-photo development evaluator and an on-device native-codec integration test.

By product decision there is no library of past documents. The full-resolution validation action of the single-page proof was removed; export renders from originals at full profile resolution. Theme/language preferences are session-only. Pinch zoom and the complete production accessibility/lifecycle matrix remain pending. Gallery picker process-recreation recovery (`retrieveLostData`) is not implemented.

## Automatically verified

- `tool/check.sh`: architecture boundaries, reproducible Pigeon/localization generation, Dart formatting, zero analyzer issues, **54 Flutter unit/widget tests** (draft/reconcile/stale-render/export/cancel/camera multi-shot/widget flows), C++ release suite.
- A PDF produced by `StreamingPdfWriter` from real RGB and grayscale JPEGs passed `qpdf --check`, `pdfinfo` (2 pages, A4/document sizes) and rendered correctly with poppler.
- Android arm64 profile APK with the new Kotlin `saveDocument` compiled (2026-10-26). The SAF picker and the Swift document picker have **not** been executed; the Swift code has not been compiled.
- Native C++ suite passes with ASan/UBSan. LeakSanitizer required execution outside the sandbox's ptrace environment; leak checks were not disabled. Only owned core/consuming test targets are instrumented, not the entire upstream OpenCV build.
- Android arm64 debug/profile compilation; final profile also built with Temurin JDK 17.0.21+9, Gradle 9.3.1, AGP 9.1.0 and NDK 28.2.13676358.
- APK signature verification, a single arm64 native ABI, bundled native notices, 16 KB ELF LOAD alignment for all packaged `.so` files and ZIP page alignment. A real 16 KB device runtime test is still required.
- Merged release manifest: CAMERA plus the app's signature-level dynamic receiver permission; no INTERNET, microphone or broad media/storage permission; `allowBackup=false`. The profile APK intentionally contains INTERNET for Flutter's local VM profiling service.
- Apple plist syntax and source integration files checked; **no Apple compilation or execution has occurred** in this Linux environment.

Build products (ignored): `build/app/outputs/flutter-apk/app-profile.apk` and `app-debug.apk`. Use the latest profile artifact for hardware measurements. Debug artifacts are not performance evidence or production releases.

## Real-photo gate: not accepted

See `fixtures/SMARTDOC.md` and `docs/quality-evidence/smartdoc-development-summary.json`.

The extra SmartDoc Challenge 1 development selection has 270 frames from 90 clips and 18 physical document models. Clips are correlated. Initial luminance detection achieved IoU >= .90 on 120/270 images. Low-contrast regression coverage and conservative local/chromatic fallbacks improve the current still RGB result to 162/270; the live luminance path achieves 142/270.

These are development measurements, not held-out results or mobile acceptance. Background labels are not Velin's ordinary/difficult categories. The remaining misses and inaccurate proposals, particularly white-on-white and occluded/cluttered scenes, prevent accepting the detector. No threshold in the approved plan has been lowered. All proposals in the technical proof therefore require explicit corner review; a geometry score must not unlock automatic acceptance.

The held-out physical models have not been evaluated for tuning. The planned Velin 700-image independent corpus, negatives, receipts and detail/shadow reference patches remain outstanding. The public development selection does not replace them.

## Required next work

1. **M1 detector:** improve proposal selection and incomplete-boundary handling against development cases, add realistic negative coverage, preserve known passing cases, and compare still/live paths. Evaluate held-out documents only after tuning is frozen.
2. **M1 hardware:** first intended device is the user's **Pixel 8a**. Its Android version/build is not yet recorded and no ADB device is attached. Run `integration_test/native_codec_test.dart`, then capture/EXIF/viewport, interruption, 100-shot, 12/24 MP memory and 30-minute thermal tests. This device does not replace the separate minimum-device and second-manufacturer release checks.
3. **Apple gate:** run the configured macOS build/CI and codec test, fix any compiler/runtime findings, then validate physical iPhone camera behavior. macOS/iPhones were not available.
4. **Multipage on device:** on the Pixel 8a, verify consecutive captures with the session kept open, memory during 100-page documents, process death/relaunch draft recovery, SAF save (including cancel and a failing provider), share sheet lifetime and a 100-page export within the quality budget. None of this has run.
5. **M3/M4:** zoom, full accessibility pass, calibrated presets and preview/final detail validation after the M1 quality gate.
6. **Remaining M5/M6:** gallery picker process-recreation recovery, in-app PDF preview, low-disk handling during export, storage usage display.
8. **M7:** complete the device matrix, release signing/icons, native/transitive notice audit, privacy manifests, offline/backup runtime tests and all publication gates.

The approval to implement the project is already given; no new approval is needed for these tasks. Hardware/corpus evidence and the failed detector gate must remain explicit rather than being replaced by synthetic successes.
