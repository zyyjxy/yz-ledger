plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.yg.ledger_app"
    compileSdk = flutter.compileSdkVersion
    // 不指定 ndkVersion：避免构建时下载 NDK（本工程没有原生代码）

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.yg.ledger_app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // LEDGER_ABI=arm64-v8a / x86_64 控制单 ABI 打包，留空则打全量
        val ledgerAbi = System.getenv("LEDGER_ABI")
        if (ledgerAbi != null && ledgerAbi.isNotBlank()) {
            ndk {
                abiFilters.clear()
                abiFilters.add(ledgerAbi)
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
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
