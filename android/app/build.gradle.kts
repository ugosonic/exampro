import java.util.Properties
import java.io.File
import org.gradle.api.GradleException
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Only the preview build updates the locally installed prototype.
// The default application ID is the existing approved Play app.
val previewBuild = System.getenv("LIFEUK_PREVIEW") == "true"
val signingFile = File(System.getenv("LIFEUK_KEY_PROPERTIES") ?: rootProject.file("key.properties").absolutePath)
val signingProperties = Properties()
if (signingFile.exists()) signingFile.inputStream().use { signingProperties.load(it) }
val releaseRequested = gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) || it.contains("bundle", ignoreCase = true) }

android {
    namespace = "com.zenovtech.citizentest"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    defaultConfig {
        applicationId = if (previewBuild) "com.example.exampro" else "com.zenovtech.citizentest"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    signingConfigs {
        create("playUpload") {
            if (signingFile.exists()) {
                keyAlias = signingProperties.getProperty("keyAlias")
                keyPassword = signingProperties.getProperty("keyPassword")
                storePassword = signingProperties.getProperty("storePassword")
                val configured = File(signingProperties.getProperty("storeFile"))
                val originalRelative = File(File(signingFile.parentFile, "app"), configured.path)
                storeFile = if (configured.isAbsolute) configured else if (originalRelative.exists()) originalRelative else File(signingFile.parentFile, configured.path)
            }
        }
    }
    buildTypes {
        release {
            if (releaseRequested && !previewBuild && !signingFile.exists()) {
                throw GradleException("Provide the existing Play upload signing key using android/key.properties or LIFEUK_KEY_PROPERTIES. Production builds never fall back to debug signing.")
            }
            signingConfig = if (previewBuild) signingConfigs.getByName("debug") else signingConfigs.getByName("playUpload")
        }
    }
}

kotlin { compilerOptions { jvmTarget.set(JvmTarget.JVM_17) } }
dependencies { coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4") }
flutter { source = "../.." }
