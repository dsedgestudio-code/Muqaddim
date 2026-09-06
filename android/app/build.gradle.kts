plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.jamiyat.muqaddim"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17

        // ⚠️ REQUIRED BY flutter_local_notifications 17+, AND THE BUILD FAILS
        // WITHOUT IT WITH AN ERROR THAT NAMES NEITHER.
        //
        // The plugin's scheduling code uses `java.time`, which does not exist
        // below API 26. Desugaring back-ports it. Leave this off and the app
        // compiles until the linker reaches the plugin, then dies with a
        // "Default interface methods are only supported starting with Android
        // N" or a missing `java.time.*` class — neither of which mentions
        // notifications, desugaring, or this file.
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.jamiyat.muqaddim"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // The other half of `isCoreLibraryDesugaringEnabled` above. Both or
    // neither — the flag alone is a build error.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
