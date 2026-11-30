import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { stream ->
        keystoreProperties.load(stream)
    }
}

fun resolveKeystoreFile(rawPath: String): File {
    val appRelative = file(rawPath)
    if (appRelative.exists()) return appRelative
    val rootRelative = rootProject.file(rawPath)
    if (rootRelative.exists()) return rootRelative
    return appRelative
}

val keyAliasProp = keystoreProperties.getProperty("keyAlias")?.trim().orEmpty()
val keyPasswordProp = keystoreProperties.getProperty("keyPassword")?.trim().orEmpty()
val storeFileProp = keystoreProperties.getProperty("storeFile")?.trim().orEmpty()
val storePasswordProp = keystoreProperties.getProperty("storePassword")?.trim().orEmpty()
val resolvedStoreFile = if (storeFileProp.isNotEmpty()) resolveKeystoreFile(storeFileProp) else null
val hasReleaseSigning = keystorePropertiesFile.exists() &&
    keyAliasProp.isNotEmpty() &&
    keyPasswordProp.isNotEmpty() &&
    storePasswordProp.isNotEmpty() &&
    resolvedStoreFile != null &&
    resolvedStoreFile.exists()

android {
    namespace = "com.hitech.hitech"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            if (hasReleaseSigning) {
                keyAlias = keyAliasProp
                keyPassword = keyPasswordProp
                storeFile = resolvedStoreFile
                storePassword = storePasswordProp
            }
        }
    }

    defaultConfig {
        applicationId = "com.hitech.hitech"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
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
