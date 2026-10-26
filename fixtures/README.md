# Reference corpus

Deterministic generated cases currently live in `native/test/engine_test.cpp`: a perspective quadrilateral, blank negative, thin stroke, color patch and padded/non-contiguous image buffer. They test correctness, not product-quality acceptance.

The planned independent Velin corpus has **not been collected**. An additional public real-photo development benchmark is described in SMARTDOC.md; it is not the final held-out product corpus. Follow docs/quality.md before declaring M1 complete. Full-resolution originals and ground truth belong in a versioned, checksummed artifact; keep a small non-sensitive subset here. Split by document and scene and record capture device, lighting, corner labels and whether all four corners are visible. Never replace held-out cases with easier examples to satisfy a threshold.
