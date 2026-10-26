# Shared image engine

Requires CMake 3.22+, C++17 and the verified OpenCV 4.14.0 source tree. No system OpenCV substitution; source builds include core/imgproc only.

```sh
python3 tool/bootstrap_native.py
cmake -S packages/velin_native/native -B build/native -G Ninja \
  -DVELIN_OPENCV_SOURCE="$PWD/.native/opencv-4.14.0" \
  -DCMAKE_BUILD_TYPE=Release
cmake --build build/native --parallel 4
ctest --test-dir build/native --output-on-failure
```

Run with `-DVELIN_SANITIZERS=ON` in a separate Debug build for address/undefined behavior checks. Synthetic tests validate geometry and ownership, not photographic quality. Real held-out corpus and hardware gates remain required.

Input RGBA buffers are borrowed with explicit row stride; output is owned RGB. Coordinates are normalized in upright source space. All callers must catch exceptions before crossing JNI/Objective-C boundaries. Cancellation is cooperative between processing stages.
