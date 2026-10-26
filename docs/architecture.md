# Architecture

## Boundaries

`features -> application -> domain`; infrastructure implements domain contracts and is injected at the application composition root. Features must not import infrastructure or other features. `design_system` has no IO. Domain must not import Flutter, Riverpod, Drift or platform code.

One application and one internal plugin are intentional. Do not extract a package for every screen.

## Sources and recipes

A source is immutable. Page recipes contain a clockwise normalized quadrilateral in upright EXIF coordinates, quarter-turn rotation, preset, shadow strength and engine version. Source coordinates use an upper-left origin, x right and y down. Pixel conversion is u*(width-1), v*(height-1).

An edit increments the page revision. Render jobs include source identity, page revision and engine version. Only results matching the current revision may be published. Preview detection is session-scoped and must not be reused uncritically as final still-image geometry.

## Persistence protocol

There is one working document and no library (ADR 0002). Write an original to a staging path, flush, atomically rename, then commit the draft that references it (temporary file, flush, atomic rename). Only then acknowledge capture. Draft and filesystem are not one transaction: launch reconciliation deletes originals not referenced by a successfully loaded draft plus interrupted writes; an unreadable draft deletes nothing. The draft stores original-relative paths and never image data or cache paths. Page deletion removes the reference immediately and the file at discard or next launch, which makes undo possible. Only an explicit discard deletes referenced originals. Previews, staged export pages and earlier exports are recreatable cache entries.

`DocumentController` serializes every native image call (the engine accepts one image job at a time). One latest-only worker renders stale previews, preferring the visible page; it pauses while the camera is open. Edits cancel an in-flight render of the same page and stale results are discarded by revision.

## Native engine

CameraX on Android and AVFoundation on iOS feed preview textures and bounded native analysis workers. Analysis uses luminance at reduced resolution, latest-frame backpressure, and throttled metadata messages. Heavy still processing is sequential. Kotlin calls C++ through JNI; Swift uses an Objective-C++ facade. No C++ exception crosses either boundary.

Camera, processing and PDF queues are bounded independently. A Future does not imply background execution. Every native entry point must explicitly dispatch IO/computation off the main thread and deliver completion safely.

The first real-photo development benchmark failed the detector's quality gate. Current still-image detection therefore supplements luminance with local-contrast and chromatic-edge fallbacks; the live path remains luminance-only. Chromatic-only proposals have a review score cap. All captured/imported proposals in the technical proof require explicit corner review until calibrated acceptance is demonstrated. Do not infer still/live quality parity or export-readiness from a geometry score.

## Export

Snapshot page order, recipes and revisions. Render each page from its original to a staged JPEG. `StreamingPdfWriter` builds the PDF in an isolate from file references, copying each JPEG as a DCTDecode XObject through a fixed buffer, so neither all images nor the whole PDF are retained. Rename the completed `.part` file only after closing successfully. The `pdf` package is not used for this path.

The file is then handed to the native save picker (`ACTION_CREATE_DOCUMENT` / `UIDocumentPickerViewController` export, which copies) or to the share sheet. A failed Android copy deletes the partially written user document.

Profiles: Compact 50% per linear dimension/JPEG 80, Balanced 75%/90, High 100%/95. No upscale. Document format derives nominal point dimensions from full rectified dimensions at 300 ppi; this does not infer physical paper size. A4/Letter fit proportionally with 8 mm margins.

## Platform lifecycle and privacy

Suspend camera and analysis on inactivity. No microphone or background camera service. Long jobs checkpoint/interruption is visible rather than promising unrestricted background execution. Export strips source photographic metadata.

Private originals, metadata and previews are excluded from Android cloud/device transfer and iOS backups. Sharing/saving creates a user-authorized external copy. Shared temporary files must outlive share-sheet dismissal and are cleaned later, not immediately.

## Decisions

Native camera ownership is deliberate: buffer access and photographic control take priority over shared-code percentage. OpenCV 4.14 is the initial core; only core/imgproc are required. Vision, direct Dart FFI, Camera2 workarounds and GPU-specific kernels require measured evidence before adoption.
