import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// A build that shows how the plans for the study tools will be, made with
// `--dart-define=PLANS_PREVIEW=true` (see lib/data/services/pretend_plans.dart).
// It's an app of its own, so it's never taken for the real one and never
// touches its notes.
val isPlansPreview = (project.findProperty("dart-defines") as String?).orEmpty()
    .split(",")
    .map { String(Base64.getDecoder().decode(it)) }
    .contains("PLANS_PREVIEW=true")

android {
    namespace = "io.github.qwerty7605.lockin_z"
    // flutter_local_notifications (reminders) needs Android 37's APIs to
    // build against; what the app runs on is set by minSdk and targetSdk.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Needed by flutter_local_notifications, for reminders.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // The app's ID on Android and Google Play. It can't change once the
        // app is published.
        applicationId = "io.github.qwerty7605.lockin_z"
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
        manifestPlaceholders["appLabel"] = "LockIn Z"
        if (isPlansPreview) {
            applicationIdSuffix = ".preview"
            manifestPlaceholders["appLabel"] = "LockIn Z Preview"
        }
    }

    buildTypes {
        release {
            // Signed with the debug key until the first release, which needs
            // its own key (docs/PLAN.md, Next).
            signingConfig = signingConfigs.getByName("debug")
            // Flutter shrinks and rewrites Android code in release builds by
            // default. That breaks ML Kit, which reads handwriting: the app
            // crashed as it opened, and again as a language downloaded.
            isMinifyEnabled = false
            isShrinkResources = false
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
    // For EmailApp.kt. The packages bring it along too, in this version.
    implementation("androidx.core:core:1.19.0")
}
