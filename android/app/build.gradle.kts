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

// Read signing only from the owner's ignored local key.properties file.
val releaseKeyProperties = Properties()
val releaseKeyPropertiesFile = rootProject.file("key.properties")
val releaseSigningConfigured = releaseKeyPropertiesFile.isFile
if (releaseSigningConfigured) {
    releaseKeyPropertiesFile.inputStream().use { releaseKeyProperties.load(it) }
    for (name in listOf("storeFile", "storePassword", "keyAlias", "keyPassword")) {
        require(!releaseKeyProperties.getProperty(name).isNullOrBlank()) {
            "Missing release signing property: $name"
        }
    }
    require(rootProject.file(releaseKeyProperties.getProperty("storeFile")).isFile) {
        "Release upload keystore file was not found"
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
        if (releaseSigningConfigured) {
            create("release") {
                storeFile = rootProject.file(releaseKeyProperties.getProperty("storeFile"))
                storePassword = releaseKeyProperties.getProperty("storePassword")
                keyAlias = releaseKeyProperties.getProperty("keyAlias")
                keyPassword = releaseKeyProperties.getProperty("keyPassword")
            }
        }
    }
    buildTypes {
        release {
            // Do not substitute the Android debug key for a Play release.
            // When the upload key is unavailable, the build is unsigned.
            if (releaseSigningConfigured) {
                signingConfig = signingConfigs.getByName("release")
            }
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
