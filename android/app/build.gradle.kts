
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // NOTE: Google Services plugin is applied conditionally below only when
    // `android/app/google-services.json` exists. This allows building the app
    // for UI testing without Firebase configuration present.
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The production signing key stays with its owner; never commit credentials.
val signingProperties = Properties()
val signingPropertiesFile = rootProject.file("key.properties")
if (signingPropertiesFile.isFile) {
    signingPropertiesFile.inputStream().use { signingProperties.load(it) }
}

fun signingValue(property: String, environment: String): String? =
    providers.environmentVariable(environment).orNull?.takeIf { it.isNotBlank() }
        ?: signingProperties.getProperty(property)?.takeIf { it.isNotBlank() }

val releaseStorePath = signingValue("storeFile", "LOQTA_ANDROID_KEYSTORE")
val releaseStorePassword = signingValue("storePassword", "LOQTA_ANDROID_STORE_PASSWORD")
val releaseKeyAlias = signingValue("keyAlias", "LOQTA_ANDROID_KEY_ALIAS")
val releaseKeyPassword = signingValue("keyPassword", "LOQTA_ANDROID_KEY_PASSWORD")
val hasReleaseSigning = listOf(releaseStorePath, releaseStorePassword, releaseKeyAlias, releaseKeyPassword)
    .all { !it.isNullOrBlank() }
val releaseStoreFile = releaseStorePath?.let { rootProject.file(it) }
val appProjectPath = project.path

// Debug compilation requires no signing secrets. A production artifact must
// never silently fall back to the debug key or an unsigned output.
gradle.taskGraph.whenReady {
    val buildsRelease = allTasks.any {
        it.project.path == appProjectPath &&
            (it.name.startsWith("assembleRelease", ignoreCase = true) ||
             it.name.startsWith("bundleRelease", ignoreCase = true) ||
             it.name.startsWith("packageRelease", ignoreCase = true) ||
             it.name.startsWith("signRelease", ignoreCase = true))
    }
    if (buildsRelease) {
        require(hasReleaseSigning && releaseStoreFile?.isFile == true) {
            "Release signing requires the approved original upload key and complete private key.properties or LOQTA_ANDROID_* configuration. Debug signing cannot be used."
        }
    }
}

android {
    namespace = "com.loqta.nba_markt"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion


    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }


    defaultConfig {
        applicationId = "com.loqta.nba_markt"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = releaseStoreFile
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
}
}

flutter {
    source = "../.."
}

// Apply Google Services plugin only if google-services.json is present
if (file("${project.projectDir}/google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
} else {
    println("google-services.json not found; skipping com.google.gms.google-services plugin.")
}
