plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Phones: 64-bit and 32-bit ARM, so older 32-bit phones can install the APK too. Emulator builds select x86_64 only.
val monovaAbis = providers.environmentVariable("MONOVA_ANDROID_ABI").orElse("arm64-v8a,armeabi-v7a").get()
    .split(",").map { it.trim() }
require(monovaAbis.isNotEmpty() && monovaAbis.all { it in setOf("arm64-v8a", "armeabi-v7a", "x86_64") }) { "Unsupported MONOVA Android ABI" }

android {
    namespace = "com.monova.monova_app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.monova.monova_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Keep phone builds compact; CI can select x86-64 for native emulator tests.
        ndk {
            abiFilters += monovaAbis
        }
    }

    // The image picker's lint check crashes on the build machine. Lint is a code-quality check, not needed to build the APK.
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    // The release key is read from environment variables, which the GitHub workflow sets from its secrets.
    // Without them (for example on a local machine) the release build falls back to the debug key.
    signingConfigs {
        create("release") {
            val keystorePath = System.getenv("ANDROID_KEYSTORE_PATH")
            if (keystorePath != null) {
                storeFile = file(keystorePath)
                storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ANDROID_KEY_ALIAS")
                keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
            }
        }
    }

    // Include only the selected CPU architecture in this APK.
    packaging {
        jniLibs {
            excludes += (setOf("x86", "x86_64", "armeabi-v7a", "arm64-v8a") - monovaAbis.toSet())
                .map { "lib/$it/**" }
        }
    }

    buildTypes {
        release {
            signingConfig = if (System.getenv("ANDROID_KEYSTORE_PATH") != null) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // Shrinks and removes unused code. The ML Kit optional recognisers are excluded in proguard-rules.pro.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

// A release APK must never be signed with the debug key. An installed copy can only be updated by an APK signed with the same
// key, so a debug-signed release would force an uninstall, which deletes the phone's data. Local test builds can opt out with
// ALLOW_DEBUG_SIGNING=1, but such builds will not update installed release copies.
tasks.matching { it.name == "assembleRelease" || it.name == "bundleRelease" }.configureEach {
    doFirst {
        if (System.getenv("ANDROID_KEYSTORE_PATH") == null && System.getenv("ALLOW_DEBUG_SIGNING") == null) {
            throw GradleException("Release build refused: the permanent keystore is not set (ANDROID_KEYSTORE_PATH). See docs/MONOVA-Setup-and-Release-Guide.md, section 6.")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// Firebase: the Google services plugin reads google-services.json. It is applied only when that file is present,
// so builds without it (the offline app) still work. The file is not stored in the repository; see firebase/SETUP.md.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}
