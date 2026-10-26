plugins {
    id("com.android.library")
}

group = "app.velin.nativebridge"
version = "0.1.0"

android {
    namespace = "app.velin.nativebridge"
    compileSdk = 36
    ndkVersion = "28.2.13676358"
    defaultConfig {
        minSdk = 31
        ndk {
            val requested = project.findProperty("target-platform")?.toString()
                ?.split(",") ?: listOf("android-arm64", "android-x64")
            abiFilters += requested.mapNotNull {
                when (it) {
                    "android-arm64" -> "arm64-v8a"
                    "android-x64" -> "x86_64"
                    else -> null
                }
            }
        }
        externalNativeBuild {
            cmake {
                arguments += "-DVELIN_OPENCV_SOURCE=${rootProject.projectDir.parentFile}/.native/opencv-4.14.0"
                cppFlags += "-std=c++17"
            }
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
        }
    }
}

kotlin { compilerOptions { jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 } }

dependencies {
    implementation("androidx.camera:camera-core:1.6.2")
    implementation("androidx.camera:camera-camera2:1.6.2")
    implementation("androidx.camera:camera-lifecycle:1.6.2")
    implementation("androidx.lifecycle:lifecycle-runtime:2.10.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.11.0")
}
