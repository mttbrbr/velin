# Measurements

Run the deterministic desktop benchmark separately from mobile acceptance:

```sh
cmake -S packages/velin_native/native -B build/native -G Ninja \
  -DVELIN_OPENCV_SOURCE="$PWD/.native/opencv-4.14.0" \
  -DVELIN_BUILD_BENCHMARKS=ON -DCMAKE_BUILD_TYPE=Release
cmake --build build/native --parallel 4
build/native/bin/velin_native_benchmark
```

The JSON includes sample counts and p50/p95 for a synthetic 960x720 detector input and a 12 MP source render, one processing thread. It excludes camera, codecs, Flutter and PDF. Never use desktop timings to close mobile performance gates. Physical reports must follow docs/quality.md and include cold-start, thermal and peak-memory measurements.

The optional real-photo evaluator uses the same compiled C++ core. See fixtures/SMARTDOC.md for checksums, CC BY attribution and physical-document splits. `--luma` evaluates the live path; the default RGB mode evaluates still-image detection. Keep the reserved validation models out of development tuning.

The application exposes the `velin.render` async trace span in Flutter DevTools, including source pixel count, requested pixel cap and revision, without image content or filenames. The technical proof's full-resolution action exercises the 24 MP cap; this is useful for physical memory/latency profiling and is not a PDF export.
