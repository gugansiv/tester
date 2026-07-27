plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.UnSpot" // Ensure this matches your new package name
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = "com.example.UnSpot" // Ensure this matches your new package name
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

// --- THIS IS THE DEPENDENCIES BLOCK FOR YOUR APP MODULE ---
dependencies {
    // Keep Play Services Base (often needed for various Google integrations)
    implementation("com.google.android.gms:play-services-base:18.2.0") 

    // NEW: Use the recommended modern YouTube Player library
    implementation("com.pierfrancescosoffritti.androidyoutubeplayer:core:12.1.0") 

    // Existing Kotlin standard library dependency (usually present by default)
    implementation("org.jetbrains.kotlin:kotlin-stdlib-jdk7:1.9.22")
}