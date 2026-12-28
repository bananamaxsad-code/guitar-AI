import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val config = Properties()
val signingFile = rootProject.file("key.properties")
if (signingFile.exists()) signingFile.inputStream().use { config.load(it) }
val defines = providers.gradleProperty("dart-defines").orNull.orEmpty().split(",").mapNotNull { item ->
    runCatching { String(Base64.getDecoder().decode(item)) }.getOrNull()
}
val withCloud = defines.any { it.startsWith("SUPABASE_URL=https://") } &&
    defines.any { it.startsWith("SUPABASE_PUBLISHABLE_KEY=sb_publishable_") }

android {
    if (withCloud) {
        sourceSets.matching { it.name in setOf("release", "profile", "debug") }.all {
            manifest.srcFile("src/online/AndroidManifest.xml")
        }
    } else {
        sourceSets.getByName("release").manifest.srcFile("src/offline/AndroidManifest.xml")
    }
    namespace = "studio.guitarai.guitar_ai"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "studio.guitarai.guitar_ai"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    androidResources { noCompress.add("task") }
    signingConfigs {
        if (signingFile.exists()) {
            create("production") {
                storeFile = rootProject.file(config.getProperty("storeFile"))
                storePassword = config.getProperty("storePassword")
                keyAlias = config.getProperty("keyAlias")
                keyPassword = config.getProperty("keyPassword")
            }
        }
    }
    buildTypes {
        release {
            // A local testing signature is deliberately separate from store signing.
            signingConfig = signingConfigs.getByName(if (signingFile.exists()) "production" else "debug")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), file("proguard-rules.pro"))
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("com.google.mediapipe:tasks-vision:1.5.0") {
        exclude(group = "com.google.ai.edge.litertlm", module = "litertlm-android")
    }
}

flutter {
    source = "../.."
}
