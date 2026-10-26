# Quality gates

These are acceptance targets, not measured results. Store evidence with commit, device, OS, build mode, dataset, temperature and p50/p95/p99. Measure on physical devices in profile/release builds.

| Metric | Target |
|---|---|
| Cold library startup, 1,000 documents | p95 <= 1.5 s |
| Camera opening, permission already granted | p95 <= 1 s |
| Capture visual feedback | <= 100 ms |
| Durable original under controlled illumination | p95 <= 2 s |
| Reduced-frame detection | p95 <= 80 ms |
| Final 12 MP render | p95 <= 2.5 s |
| Frames exceeding active refresh budget | < 1% |
| Preview outside capture windows | stable 30 fps |
| 100-page Balanced PDF including missing renders | <= 180 s |
| 12 MP path peak process memory | <= 384 MiB |
| 24 MP import/render peak | <= 512 MiB |
| 100-page export peak over equivalent single-page export | <= 32 MiB |

UI frame budgets: 16.67 ms at 60 Hz, 8.33 ms at 120 Hz. Camera, detector and UI frequencies are separate. Use Flutter DevTools, Perfetto/Android memory tools, and Instruments/Memory Graph. Include 30-minute thermal/lifecycle sessions.

## Dataset

At least 700 independent images: 300 development; held-out 200 ordinary, 100 difficult, 100 negatives. Add 40 live sequences. Split by physical document and scene, never by adjacent video frames. Keep a small deterministic fixture subset in the repository and a checksummed manifest for the full corpus. Do not use private user documents in CI.

Cases: perspective, shadows, receipts, 6 pt text, pencil, colored annotations, reflection, cluttered backgrounds, multiple rectangles, partial documents, EXIF rotations/mirroring, JPEG/PNG/HEIC, corrupt and oversized inputs.

| Detection/quality | Gate |
|---|---|
| Ordinary cases | >= 95% with quad IoU >= .90 |
| Difficult cases | >= 85% with quad IoU >= .85 |
| Negative false positives | <= 2/100 |
| Accepted corner error | p95 <= 1.5% image diagonal |
| Stationary jitter | p95 <= .5% diagonal |
| Controlled geometry references | no content clipping |
| High PDF JPEG vs pre-encoding render | SSIM >= .98 plus thin-stroke review |

SSIM against an unprocessed original is not an enhancement-quality score. Use annotated detail patches and human review. Do not auto-update goldens or tune on held-out samples.

## Release

All 12 MVP requirements need implementation and acceptance evidence. Require two Android manufacturers (including 4 GB baseline) and two iPhones (including minimum supported class and a high-refresh model). Test 100 end-to-end sessions, ten 100-page exports per platform, process death during persistence, low disk, permissions, interruptions, offline operation and 16 KB Android memory pages. Verify VoiceOver/TalkBack, 200% text, reduced motion and both themes/languages.

No unresolved data-loss, corruption, core-flow crash or incorrect-export defect. Recheck store SDK/privacy requirements and bundled licenses at release time. iOS is not validated until built on macOS and exercised on physical iPhones.
