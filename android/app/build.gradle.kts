plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.shalla.shalla_games"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.shalla.shalla_games"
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
    }

    signingConfigs {
        create("shalla") {
            storeFile = System.getenv("SHALLA_KS")?.let { file(it) }
            storePassword = System.getenv("SHALLA_KS_PASS")
            keyAlias = System.getenv("SHALLA_KS_ALIAS") ?: "shalla"
            keyPassword = System.getenv("SHALLA_KS_PASS")
        }
    }

    androidResources {
        noCompress += listOf("so")
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
            // Flutter builds armv7 and arm64 only. The plugin libraries still
            // come out for x86_64, and an ABI folder that has no Flutter engine
            // is an install that dies on the first launch, so drop the extras.
            excludes += listOf("lib/x86_64/**", "lib/x86/**", "lib/mips/**")
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("shalla")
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
