import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: android/key.properties (storeFile, storePassword, keyAlias,
// keyPassword — never committed, see android/.gitignore), else the
// ANDROID_KEYSTORE_PATH / ANDROID_KEYSTORE_PASSWORD / ANDROID_KEY_ALIAS /
// ANDROID_KEY_PASSWORD environment variables (CI). storeFile in key.properties
// is resolved from android/app/. With neither, a release build is signed with
// the debug key, and Gradle says so.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

fun signingValue(property: String, env: String): String? =
    (keyProperties.getProperty(property) ?: System.getenv(env))?.takeIf { it.isNotBlank() }

val releaseStoreFile = signingValue("storeFile", "ANDROID_KEYSTORE_PATH")
val releaseStorePassword = signingValue("storePassword", "ANDROID_KEYSTORE_PASSWORD")
val releaseKeyAlias = signingValue("keyAlias", "ANDROID_KEY_ALIAS")
val releaseKeyPassword = signingValue("keyPassword", "ANDROID_KEY_PASSWORD")
val hasReleaseKey = releaseStoreFile != null && releaseStorePassword != null &&
    releaseKeyAlias != null && releaseKeyPassword != null

// Discord's SDK, when tool/discord_sdk.sh put it here: it is not ours to hand
// out, and without it the app builds with no Discord.
val discordSdk = rootProject.file("../discord_social_sdk/lib/release/discord_partner_sdk.aar")
val hasDiscord = discordSdk.exists()

android {
    namespace = "io.github.ales_drnz.flumael"
    // flutter_local_notifications is built on 37; Flutter 3.50 still defaults to 36.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications needs the newer Java APIs on old
        // Android versions (desugaring), and Java 17.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The one id of every platform.
        applicationId = "io.github.ales_drnz.flumael"
        minSdk = 26
        // Not Flutter's own: from 37 the local network asks for a permission,
        // and servers, shares and rooms would be out of reach without it.
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
        }
    }
}

if (!hasReleaseKey) {
    gradle.taskGraph.whenReady {
        if (allTasks.any { it.project == project && it.name.contains("Release") }) {
            logger.warn(
                "Flumael: no release key (android/key.properties or the " +
                    "ANDROID_KEYSTORE_* variables) — the release build is signed with the debug key.",
            )
        }
    }
}

android.sourceSets.getByName("main").kotlin
    .directories.add(if (hasDiscord) "src/discord/kotlin" else "src/noDiscord/kotlin")

if (hasDiscord) {
    androidComponents.onVariants { variant ->
        variant.sources.manifests.addStaticManifestFile("src/discord/AndroidManifest.xml")
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // The age range that some laws make an app ask for (AgeRange.kt).
    implementation("com.google.android.play:age-signals:0.0.6")
    if (hasDiscord) {
        implementation(files(discordSdk))
        // The page where an account is linked.
        implementation("androidx.browser:browser:1.9.0")
    }
}
