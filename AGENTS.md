# Velin engineering rules

Read README.md, docs/architecture.md and docs/status.md before changing behavior.

- Keep domain independent of Flutter, storage, platform messages and Riverpod.
- Widgets consume application state. They do not manage files or call platform APIs.
- Sources are immutable. Persist recipes and monotonically increasing revisions.
- Never send full image buffers over platform channels. Use paths and metadata.
- Native operations must leave the platform UI thread before doing IO or computation.
- Bound queues, decode dimensions and caches; release camera frames on every path.
- Attach job/session/revision identities to asynchronous results. Discard stale work.
- Never delete a confirmed original to recover disk space.
- Do not change dependencies, public contracts, goldens or acceptance thresholds as an incidental fix.
- Keep code and engineering documentation in English; localize all user-visible strings.
- Do not hand-edit generated files. Check generated output is reproducible.
- Changes must include behavior-appropriate tests and pass tool/check.sh.
- Native changes need native tests; hardware claims require physical-device evidence.
- Do not mark iOS, camera quality, memory or release gates complete based on Android or simulated tests.
- Keep each task scoped. Do not introduce OCR, accounts, cloud, analytics, auto-capture or PDF editing.

Completion reports must distinguish implemented, automatically verified, hardware-verified and blocked work.
