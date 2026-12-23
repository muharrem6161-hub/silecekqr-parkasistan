plugins {
    id("com.android.application")
    // Flutter Gradle eklentisi Android ve Kotlin eklentilerinden sonra uygulanmalıdır.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "tr.edu.atauni.silecekqr_parkasistan"
    // flutter_local_notifications 23.x en az compileSdk 37 ister.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications zamanlanmış bildirimler için Java 8+ API
        // desugaring ister (eski Android sürümleriyle uyumluluk).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "tr.edu.atauni.silecekqr_parkasistan"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Ders projesi teslimi için APK debug anahtarıyla imzalanır; böylece
            // "flutter build apk --release" ek anahtar dosyası olmadan çalışır.
            // Play Store'a yüklenecekse kendi keystore dosyanızla değiştirin.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
