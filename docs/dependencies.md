# Dependency baseline

Planning verification: 2026-10-26. Resolve and compile before declaring compatibility. Versions are intentionally exact in manifests; commit lockfiles. Native downloads require a SHA-256 checksum. Preserve all upstream notices, including transitive components. No blanket dependency overrides.

| Dependency | Baseline | License | Source |
|---|---|---|---|
| Flutter / bundled Dart | 3.47.8 / 3.13.7 | BSD-3-Clause | https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json |
| flutter_riverpod | 3.4.3 | MIT | https://pub.dev/packages/flutter_riverpod |
| drift / drift_dev | 2.35.3 / 2.35.2 | MIT | https://pub.dev/packages/drift |
| sqlite3 binding | 3.8.0 | MIT | https://pub.dev/packages/sqlite3 |
| pigeon | 29.0.11 | BSD-3-Clause | https://pub.dev/packages/pigeon |
| build_runner | 2.17.1 | BSD-3-Clause | https://pub.dev/packages/build_runner |
| CameraX | 1.6.2 | Apache-2.0 | https://developer.android.com/jetpack/androidx/releases/camera |
| lifecycle-runtime | 2.10.0 | Apache-2.0 | https://developer.android.com/jetpack/androidx/releases/lifecycle |
| kotlinx-coroutines-android | 1.11.0 | Apache-2.0 | https://github.com/Kotlin/kotlinx.coroutines |
| OpenCV | 4.14.0 | Apache-2.0 | https://opencv.org/license/ |
| pdf | 3.13.1 | Apache-2.0 | https://pub.dev/packages/pdf/changelog |
| image_picker | 1.2.4 | BSD-3-Clause, Apache-2.0 | https://pub.dev/packages/image_picker |
| path_provider | 2.1.6 | BSD-3-Clause | https://pub.dev/packages/path_provider |
| share_plus | 13.3.1 | BSD-3-Clause | https://pub.dev/packages/share_plus |

Flutter's Android template uses compile/target SDK 36, AGP 9.1.0, Gradle 9.3.1 and NDK 28.2.13676358; minSdk is 31. iOS deployment target is 17.0. No sqlite3_flutter_libs is needed with this Drift baseline.

Regenerate NOTICE data from the resolved dependency graph before release. This table is not a substitute for the licenses shipped in actual binaries.

Android dependency insight verified coroutines 1.11.0 selected by share_plus over older transitive requests; the native declaration is aligned with that resolved version. Lifecycle 2.10.0 and coroutine licenses were also checked in their downloaded upstream Maven POMs. No Gradle version force or override is used.
