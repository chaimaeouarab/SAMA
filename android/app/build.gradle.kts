plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "ma.sama.sama"
    // permission_handler_android demande Android 37 ; Flutter propose encore 36.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "ma.sama.sama"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Clé de signature donnée par le pipeline (variables GitLab masquées), jamais écrite ici.
    signingConfigs {
        System.getenv("SAMA_KEYSTORE")?.let { magasin ->
            create("sama") {
                storeFile = file(magasin)
                storePassword = System.getenv("SAMA_KEYSTORE_MDP")
                keyAlias = System.getenv("SAMA_CLE_ALIAS")
                keyPassword = System.getenv("SAMA_CLE_MDP")
            }
        }
    }

    buildTypes {
        release {
            // Sans cette clé : clé de test, suffisante pour essayer l'APK, pas pour le distribuer.
            signingConfig = signingConfigs.findByName("sama") ?: signingConfigs.getByName("debug")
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
