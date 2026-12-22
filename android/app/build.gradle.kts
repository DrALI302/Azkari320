import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: uses android/key.properties when it exists (never committed),
// otherwise falls back to debug signing so CI can still produce an installable APK.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.drali302.azkari"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications needs java.time on older Android versions.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.drali302.azkari"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            // AGP 9 shrinks resources and code by default. This app points at
            // drawables and (later) adhan sounds by name from Dart, which the
            // shrinker cannot see, so it deletes them and notifications fail
            // with "invalid_icon". Keep both off until the app has a reason.
            isMinifyEnabled = false
            isShrinkResources = false
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Periodic fallback for the daily reminders: WorkManager keeps running on
    // ColorOS where a frozen alarm does not.
    implementation("androidx.work:work-runtime-ktx:2.9.1")
}

// The user's own adhan recordings live in src/personal/res and are compiled in
// only when -PpersonalAdhan=true is passed. The Play build never passes it, so
// those files cannot reach the store artifact. See licenses/PERSONAL-ADHAN.txt.
android {
    sourceSets {
        getByName("main") {
            val personal = System.getenv("PERSONAL_ADHAN") == "true"
            if (personal) {
                res.srcDirs("src/personal/res")
            }
        }
    }
}

flutter {
    source = "../.."
}
