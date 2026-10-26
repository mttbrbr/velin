# Delivery sequence

Tasks require a narrow behavior, allowed modules, non-goals, tests and demonstrable acceptance evidence. Do not equate source implementation with milestone completion.

| Gate | Delivery | Required acceptance |
|---|---|---|
| M0 | Reproducible SDK/dependencies, application/plugin, CI, domain contracts, quality documentation | Dart/native checks; Android build; Apple compile must run on macOS |
| M1 | Single-page camera/import/detection/crop/filter proof | Real held-out image corpus, 100 repeated captures/device, camera transforms and performance measurements |
| M2 | Drift metadata, immutable sources, incremental durable pages, crash reconciliation, drafts, rename/delete | Process termination at every commit boundary; no acknowledged page loss; migration tests |
| M3 | Production capture/crop UX and accessibility | EXIF/viewport combinations, precise touch/zoom, VoiceOver/TalkBack, interruptions |
| M4 | Calibrated five-preset editor and controlled shadow correction | Detail patches, human review, preview/final equivalence and timing budgets |
| M5 | Multipage, gallery recovery and library, 1/10/100 pages | Bounded queues/memory, no duplicates, stable order and picker process-recreation recovery |
| M6 | Streaming PDF/export/preview/native save/share | 100-page timing/memory, compression/detail, cancellation, low disk, both native readers |
| M7 | Release candidate | Full docs/quality.md gates, licenses, privacy manifests, offline audits, two devices/platform |

Current delivery evidence is in docs/status.md. M2-M7 are not silently replaced by the single-page technical proof. Preserve the M1 measurement gate before broadening the production editor.
