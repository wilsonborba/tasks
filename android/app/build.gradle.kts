plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.asodya.tasks"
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
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.asodya.tasks"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val releaseKeystorePath = System.getenv("TASKS_RELEASE_KEYSTORE_PATH")
    val releaseKeystorePassword = System.getenv("TASKS_RELEASE_KEYSTORE_PASSWORD")
    val releaseKeyAlias = System.getenv("TASKS_RELEASE_KEY_ALIAS")
    val releaseKeyPassword = System.getenv("TASKS_RELEASE_KEY_PASSWORD")
    val hasReleaseSigning = !releaseKeystorePath.isNullOrBlank() &&
        !releaseKeystorePassword.isNullOrBlank() &&
        !releaseKeyAlias.isNullOrBlank() &&
        !releaseKeyPassword.isNullOrBlank() &&
        file(releaseKeystorePath!!).isFile

    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseKeystorePath!!)
                storePassword = releaseKeystorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
                enableV1Signing = true
                enableV2Signing = true
                enableV3Signing = true
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                signingConfig = null
                tasks.matching {
                    it.name.contains("Release", ignoreCase = true) &&
                        (it.name.startsWith("assemble") || it.name.startsWith("bundle"))
                }.configureEach {
                    doFirst {
                        throw GradleException(
                            "Release builds require TASKS_RELEASE_KEYSTORE_PATH, " +
                                "TASKS_RELEASE_KEYSTORE_PASSWORD, TASKS_RELEASE_KEY_ALIAS, " +
                                "and TASKS_RELEASE_KEY_PASSWORD. " +
                                "Debug signing for release builds is forbidden."
                        )
                    }
                }
            }
        }
    }
}

flutter {
    source = "../.."
}
