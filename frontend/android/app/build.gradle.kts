plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.mochi.fitsleep.mochi_fit_sleep"
    compileSdk = 35
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.mochi.fitsleep.mochi_fit_sleep"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = 35
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // An explicit signing request must never fall back to the test certificate.
    val channel = providers.gradleProperty("mochiSigning").orElse("test").get()
    require(channel in setOf("test", "distribution")) { "Invalid mochiSigning" }
    if (channel == "distribution") {
        fun required(name: String) = System.getenv(name)?.takeIf { it.isNotBlank() }
            ?: error("Missing signing variable $name")
        signingConfigs.create("distribution") {
            val key = file(required("MOCHI_KEYSTORE")).canonicalFile
            require(key.isFile && !key.toPath().startsWith(rootProject.projectDir.parentFile.canonicalFile.parentFile.toPath())) {
                "Use a keystore outside the source tree"
            }
            storeFile = key
            storePassword = required("MOCHI_STORE_PASSWORD")
            keyAlias = required("MOCHI_KEY_ALIAS")
            keyPassword = required("MOCHI_KEY_PASSWORD")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (channel == "distribution") channel else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
