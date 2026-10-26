# ADR 0001: Shared image core with native camera ownership

Status: accepted implementation baseline, photographic acceptance pending.

The approved product prioritizes camera quality and offline deterministic processing. Flutter owns UI/state; CameraX and AVFoundation own capture, codecs and texture buffers. Only metadata and private paths cross a generated Pigeon bridge. C++17/OpenCV core/imgproc supplies detection, homography and presets through JNI and Objective-C++.

The additional native integration cost is explicit. Do not add a Camera2 backend, Vision detector, direct Dart FFI or GPU implementation without a measured failing case and an ADR. Native libraries are built from a checksum-verified OpenCV 4.14.0 archive, with sample apps, Java bindings, Python and nonfree modules disabled.

Android uses AGP's built-in Kotlin rather than a separate KGP application. The Kotlin opt-out is changed, but `android.newDsl=false` remains required: an actual build with the new DSL failed inside Flutter 3.47.8's Gradle plugin with an ApplicationExtensionImpl/AbstractAppExtension cast error. Revisit this compatibility switch when upgrading Flutter, never silently patch the SDK. iOS uses CocoaPods for the internal mixed Swift/Objective-C++ plugin and an explicitly built minimal XCFramework; run `flutter config --no-enable-swift-package-manager` before configuring the Apple host. No prebuilt unverified OpenCV pod is used.

Coordinate/crop/rotation correctness and performance still need physical-device evidence. Passing shared-core synthetic tests does not close this decision's validation gate.
