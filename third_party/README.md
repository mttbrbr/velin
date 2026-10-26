# Native third-party notices

OpenCV 4.14.0: Apache-2.0. The archive SHA-256 is pinned in tool/bootstrap_native.py.

Carotene HAL: NVIDIA/OpenCV BSD-3-Clause notice, copied from the source header in the same verified archive. Android CPU feature support: Apache-2.0 (AOSP), notice included separately.

The source build excludes nonfree modules and unneeded image codecs, video, DNN, samples and Java/Python bindings. Platform codecs are supplied by the OS.

Dart package versions/content hashes are fixed in pubspec.lock and their licenses are included by Flutter's generated NOTICES asset. AndroidX/CameraX, Kotlin and coroutines also require their upstream Apache-2.0 notices. A final native/transitive SBOM and distributed notices review remain an M7 gate; do not treat this directory alone as a completed release audit.
