import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Read only the device connector credential, never account API credentials.
// This also configures ordinary `flutter run` builds without extra CLI flags.
val connectorEnv = rootProject.file("../.env")
val connectorToken = if (connectorEnv.isFile) {
    connectorEnv.readLines().firstOrNull {
        it.trimStart().startsWith("CF_TUNNEL_TOKEN=")
    }?.substringAfter('=')?.trim()?.removeSurrounding("\"")?.removeSurrounding("'") ?: ""
} else ""
require(connectorToken.isEmpty() || Regex("[A-Za-z0-9_+/=\\-]{40,}").matches(connectorToken)) {
    "Invalid CF_TUNNEL_TOKEN in the local .env"
}

// Provide the same public settings to flutter run, IDE launches and hot restarts.
// Register this asset only on the debug source set. Never copy the config folder.
val debugAccountAssets = layout.buildDirectory.dir("generated/hostanyDebugAssets")
val prepareDebugAccounts = tasks.register<Exec>("prepareDebugAccounts") {
    val repo = rootProject.projectDir.parentFile
    val config = repo.resolve("config/supabase.development.json")
    val validator = repo.resolve("tool/validate_hosted_config.dart")
    val output = debugAccountAssets.get().file("flutter_assets/hostany-debug.json").asFile
    val properties = Properties()
    rootProject.file("local.properties").inputStream().use { properties.load(it) }
    val dart = File(properties.getProperty("flutter.sdk"),
        "bin/cache/dart-sdk/bin/" + if (File.separatorChar == '/') "dart" else "dart.exe")
    inputs.files(config, validator, repo.resolve("lib/services/hosted_auth_config.dart"),
        repo.resolve("lib/services/management_api_config.dart"))
    outputs.file(output)
    workingDir(repo)
    commandLine(dart, validator, config, "--debug-asset", output)
}

tasks.matching { it.name == "mergeDebugAssets" }.configureEach {
    dependsOn(prepareDebugAccounts)
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
    }
}

android {
    sourceSets.getByName("debug").assets.srcDir(debugAccountAssets.get().asFile)
    namespace = "com.example.buildify_flutter"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    buildFeatures { buildConfig = true }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        buildConfigField("String", "CF_TUNNEL_TOKEN", "\"$connectorToken\"")
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.buildify_flutter"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    // Force AGP to extract jniLibs into nativeLibraryDir on install.
    // We use jniLibs to ship llama-server (renamed to libllama-server.so) and
    // its companion .so files so Android allows executing the binary.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.browser:browser:1.8.0")
    testImplementation("junit:junit:4.13.2")
}

configurations.all {
    resolutionStrategy {
        force("androidx.browser:browser:1.8.0")
        force("androidx.core:core:1.13.1")
        force("androidx.core:core-ktx:1.13.1")
    }
}
