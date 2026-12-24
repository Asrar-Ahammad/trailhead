import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

// Keep update signatures stable unless a distribution build is explicitly requested.
val distribution = providers.environmentVariable("TRAILHEAD_DISTRIBUTION").orNull == "true"
android {
    namespace = "com.trailhead.trailhead_mobile"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.trailhead.trailhead_mobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (distribution) {
        val signingFile = rootProject.file("key.properties")
        require(signingFile.isFile) { "Distribution requires android/key.properties" }
        val credentials = Properties().apply { signingFile.inputStream().use { load(it) } }
        fun requiredValue(name: String) = requireNotNull(credentials.getProperty(name)?.takeIf { it.isNotBlank() }) {
            "Missing distribution signing setting: $name"
        }
        signingConfigs.create("distribution") {
            storeFile = file(requiredValue("storeFile"))
            storePassword = requiredValue("storePassword")
            keyAlias = requiredValue("keyAlias")
            keyPassword = requiredValue("keyPassword")
        }
    }

    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName(if (distribution) "distribution" else "debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
