import java.io.FileInputStream
import java.util.Properties

// ⚠️ THE RELEASE SIGNING KEY, AND IT IS NOT IN THIS REPOSITORY.
//
// `android/key.properties` names the keystore and holds its passwords. It is
// gitignored and must stay that way: anyone with that file and the .jks can
// publish an update to this app under the organisation's name.
//
// When the file is absent — a fresh clone, CI, another developer — the release
// build falls back to the DEBUG key below rather than failing. That keeps
// `flutter run --release` working for everybody, and it is also why the
// fallback is dangerous if forgotten: a debug-signed bundle builds perfectly
// and Play rejects it on upload. `verifySigning` below turns that into an
// error at build time instead of a surprise at the Play Console.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        FileInputStream(keystorePropertiesFile).use { load(it) }
    }
}
val hasReleaseKey = keystorePropertiesFile.exists()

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
        // The organisation's own id, registered on Play. Changing it after the
        // first upload publishes a SECOND, unrelated app — existing installs
        // never see an update and their data does not follow them.
        applicationId = "com.jamiyat.muqaddim"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Both come from `pubspec.yaml`'s `version:` — `1.0.0+1` means
        // versionName 1.0.0 and versionCode 1. ⚠️ PLAY REFUSES A versionCode IT
        // HAS ALREADY SEEN, so the `+n` must go up for every upload, including
        // one that only replaces a rejected bundle.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (hasReleaseKey) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                // Debug keys, so `flutter run --release` still works without
                // the keystore. NOT uploadable — see `verifySigning`.
                signingConfigs.getByName("debug")
            }
        }
    }
}

// ⚠️ A DEBUG-SIGNED BUNDLE BUILDS PERFECTLY AND IS REJECTED ON UPLOAD, after
// a ten-minute build and a trip to the Play Console. This fails it here
// instead, and only for `bundleRelease` — the task that exists to be uploaded.
// `assembleRelease` and `flutter run --release` are untouched, because those
// are for testing on a device and the debug key is fine for that.
//
// ⚠️ ON THE TASK GRAPH, NOT IN `doFirst`. A `doFirst` on `bundleRelease` runs
// after everything that task depends on has already been built — so the guard
// would fire at the END of the ten-minute build it exists to save. `whenReady`
// runs once the graph is known and before anything executes.
gradle.taskGraph.whenReady {
    val buildingBundle = allTasks.any { it.name == "bundleRelease" }
    if (buildingBundle && !hasReleaseKey) {
        throw GradleException(
            "Cannot build an uploadable bundle: android/key.properties is " +
            "missing, so this would be signed with the DEBUG key and the " +
            "Play Console would reject it.\n\n" +
            "Create the upload key once:\n" +
            "  keytool -genkey -v -keystore android/app/upload-keystore.jks \\\n" +
            "    -keyalg RSA -keysize 2048 -validity 10000 -alias upload\n\n" +
            "Then write android/key.properties (gitignored):\n" +
            "  storePassword=<what you just typed>\n" +
            "  keyPassword=<what you just typed>\n" +
            "  keyAlias=upload\n" +
            "  storeFile=upload-keystore.jks\n\n" +
            "Back the .jks up somewhere you will still have in five years."
        )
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
