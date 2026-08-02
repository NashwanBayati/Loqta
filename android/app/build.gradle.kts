
plugins {
    id("com.android.application")
    id("kotlin-android")
    // NOTE: Google Services plugin is applied conditionally below only when
    // `android/app/google-services.json` exists. This allows building the app
    // for UI testing without Firebase configuration present.
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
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
        versionCode = 11 // Passe ggf. an
        versionName = "1.1.0" // Passe ggf. an
    }

    signingConfigs {
        create("release") {
            storeFile = file("../release-key.jks")
            storePassword = "12120012@"
            keyAlias = "release"
            keyPassword = "12120012@"
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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
