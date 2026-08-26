pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    // Pinned below the Flutter template's default (AGP 9.x / Kotlin 2.4.x,
    // which requires "Built-in Kotlin" support that several plugins in the
    // current ecosystem — workmanager_android, flutter_timezone,
    // objectbox_flutter_libs, camera_android_camerax — don't yet support,
    // producing broken compile-task graphs. AGP 8.7 / Kotlin 2.1 is the
    // stable, broadly plugin-compatible combination as of this writing.
    id("com.android.application") version "8.13.0" apply false
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
}

include(":app")
