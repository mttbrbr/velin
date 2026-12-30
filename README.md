# Velin

An offline document scanner for Android 12+ and iOS 17+, built with Flutter and a shared native image engine.

**Current delivery: multipage scan-to-PDF candidate. Not release-accepted.**
Multipage capture/import, a recoverable draft, per-page editing and streaming PDF export with system save/share are implemented and automatically tested. The detector quality gate, physical-device validation and the Apple build are still pending. See [current evidence and remaining work](docs/status.md).

<p align="center"><img src="docs/images/home.webp" width="260" alt="Velin home screen"></p>

Only the source code is distributed: there is no prebuilt app.

## Development

Use Flutter **3.47.8** (bundled Dart **3.13.7**). SDK downloads and native build products belong outside tracked source.

Optional verified bootstrap (Python 3.12+, Linux/macOS):

```sh
python3 tool/bootstrap_flutter.py
python3 tool/bootstrap_native.py
export PATH="$PWD/.native/flutter/bin:$PATH"
```

```sh
flutter pub get --enforce-lockfile
dart run pigeon --input packages/velin_native/pigeons/messages.dart
flutter gen-l10n
./tool/check.sh
```

The native core can be built independently on Linux/macOS with CMake and a C++17 compiler. See `packages/velin_native/native/README.md`.

For Android, install JDK 17, Android SDK 36, Build Tools 36.0.0, NDK 28.2.13676358 and CMake 3.22.1. Physical phone builds target arm64; x86_64 is reserved for emulators. Do not build a 32-bit APK.

```sh
flutter build apk --profile --target-platform android-arm64
flutter run --profile -d <device-id>
flutter test integration_test/native_codec_test.dart -d <device-id>
```

The native-codec integration test uses generated non-sensitive color quadrants and verifies real platform decode, orientation, JNI/Objective-C++ processing and source immutability. It does not request camera access. Actual camera tests are a separate physical-device gate.

For Apple development, use macOS/Xcode, run `flutter config --no-enable-swift-package-manager`, build the minimal framework with `python3 tool/build_opencv_ios.py`, then `flutter build ios --simulator --debug --no-codesign`. The script builds the simulator slice for the host CPU and the device slice for arm64. No Apple build has been executed in the current Linux environment.

Do not treat a passing desktop unit test as evidence of camera quality or iOS compatibility. Current implementation and validation evidence are recorded in [docs/status.md](docs/status.md).

## Product defaults

- Manual capture with automatic document guidance.
- Up to 100 pages; immutable sources and non-destructive recipes.
- Monochrome UI, system/light/dark appearance, Italian and English.
- One recoverable working document (no in-app library, see ADR 0002); originals are private and excluded from system backups.
- Export via the system save picker or share sheet.
- PDF document proportions by default, plus A4 and Letter.
- No accounts, OCR, cloud, advertisements or analytics.

## Architecture

Flutter owns presentation and application coordination. The `velin_native` plugin owns camera sessions, platform codecs and OS services. C++/OpenCV owns detection, homography and filters. A single JSON draft stores metadata; images stay in private files. PDF generation runs in a background isolate and streams JPEGs from disk.

See [architecture](docs/architecture.md), [quality gates](docs/quality.md) and [dependency policy](docs/dependencies.md).

## License

[MIT](LICENSE). Third-party code keeps its own licence: see [third_party](third_party/README.md).
