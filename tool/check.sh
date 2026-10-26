#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
flutter --version --machine | python3 -c 'import json,sys; v=json.load(sys.stdin)["frameworkVersion"]; assert v == "3.47.8", "Use approved Flutter 3.47.8, got " + v'
python3 tool/check_architecture.py
python3 tool/check_generated.py
dart format --output=none --set-exit-if-changed lib test integration_test packages/velin_native/pigeons
flutter analyze --no-pub --fatal-infos
flutter test --no-pub
cmake -S packages/velin_native/native -B build/native -G Ninja \
  -DVELIN_OPENCV_SOURCE="${VELIN_OPENCV_SOURCE:-$PWD/.native/opencv-4.14.0}" \
  -DCMAKE_BUILD_TYPE=Release
cmake --build build/native --parallel 4
ctest --test-dir build/native --output-on-failure
