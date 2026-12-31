import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Push (Firebase): the project's google-services.json (from the Firebase console, app id com.talkbie.app) turns it
// on. Without it the app builds and runs, and rings only while it is open.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Release signing (docs/PLAY-RELEASE.md). The upload key and its passwords live OUTSIDE the repository:
// tool/create_upload_key.sh writes them to ~/.talkbie/android-upload/ and they are backed up in a password
// manager. Gradle finds them through TALKBIE_ANDROID_KEY_PROPERTIES (or an ignored android/key.properties).
// Google Play keeps the app signing key (Play App Signing); this key only proves an upload comes from us,
// and Google can reset it if it is lost.
val keyPropertiesFile: File =
    System.getenv("TALKBIE_ANDROID_KEY_PROPERTIES")?.takeIf { it.isNotBlank() }?.let { file(it) }
        ?: rootProject.file("key.properties")
val keyProperties = Properties().apply {
    if (keyPropertiesFile.exists()) FileInputStream(keyPropertiesFile).use { load(it) }
}
val hasUploadKey = keyPropertiesFile.exists()
val signingKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")

if (hasUploadKey) {
    val missing = signingKeys.filter { keyProperties.getProperty(it).isNullOrBlank() }
    if (missing.isNotEmpty()) {
        throw GradleException("$keyPropertiesFile is missing: ${missing.joinToString()}")
    }
}

android {
    namespace = "com.talkbie.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // Permanent once the first build is uploaded to Play.
        applicationId = "com.talkbie.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // the website that sends sign-in links (see AndroidManifest.xml)
        manifestPlaceholders["ocSiteHost"] = (project.findProperty("ocSiteHost") as String?) ?: "localhost"
    }

    signingConfigs {
        if (hasUploadKey) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Without the upload key a release still builds for local testing (`flutter run --release`,
            // an APK to hand to a tester), signed with the debug key; a Play bundle is refused below.
            signingConfig = signingConfigs.getByName(if (hasUploadKey) "release" else "debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Private and encrypted messages are translated on the phone (Translate.kt). Approved by the owner, 30 Dec 2026.
    implementation("com.google.mlkit:translate:17.0.3")
    implementation("com.google.mlkit:language-id:17.0.6")
    // the round picture on the page of a call that rings (Rings.kt): the version the ringing plugin brings itself
    implementation("de.hdodenhof:circleimageview:3.1.0")
    // a part of a video (Videos.kt): the version the video_compress plugin brings itself
    implementation("com.otaliastudios:transcoder:0.10.5")
}

// A bundle signed with the debug key would be rejected by Play, or worse, registered as the upload key by
// mistake: refuse to build one.
gradle.taskGraph.whenReady {
    val bundlesRelease = allTasks.any { it.name.startsWith("bundle") && it.name.endsWith("Release") }
    if (bundlesRelease && !hasUploadKey) {
        throw GradleException(
            "No upload key: set TALKBIE_ANDROID_KEY_PROPERTIES to the key.properties written by " +
                "tool/create_upload_key.sh (docs/PLAY-RELEASE.md, \"Signing\").",
        )
    }
}
