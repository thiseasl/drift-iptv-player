import java.io.FileInputStream
import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.serialization)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.ksp)
}

// TMDB bearer token is read from local.properties (git-ignored) for developer builds.
// IMPORTANT: BuildConfig values are packaged in the APK and are extractable; this is not
// a secure secret store. Use only a restricted/public client token or a server-side proxy.
val localProps: Properties = Properties().apply {
    val file = rootProject.file("local.properties")
    if (file.exists()) FileInputStream(file).use { load(it) }
}
val tmdbBearerToken: String = localProps.getProperty("TMDB_BEARER_TOKEN", "")
val driftSupabaseUrl: String = localProps.getProperty("DRIFT_SUPABASE_URL", "")
val driftSupabaseAnonKey: String = localProps.getProperty("DRIFT_SUPABASE_ANON_KEY", "")
fun String.asBuildConfigString(): String = "\"${replace("\\", "\\\\").replace("\"", "\\\"")}\""

android {
    namespace = "com.drift.iptvplayer"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.drift.iptvplayer"
        minSdk = 29
        targetSdk = 36
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        versionCode = 1
        versionName = "0.1.0"

        buildConfigField("String", "TMDB_BEARER_TOKEN", tmdbBearerToken.asBuildConfigString())
        buildConfigField("String", "DRIFT_SUPABASE_URL", driftSupabaseUrl.asBuildConfigString())
        buildConfigField("String", "DRIFT_SUPABASE_ANON_KEY", driftSupabaseAnonKey.asBuildConfigString())
    }

    signingConfigs {
        // Release keystore is read from local.properties. Never sign a store build with
        // the debug key; configure RELEASE_STORE_FILE and its credentials before release.
        val storeFilePath = localProps.getProperty("RELEASE_STORE_FILE")
        if (!storeFilePath.isNullOrBlank()) {
            create("release") {
                storeFile = rootProject.file(storeFilePath)
                storePassword = localProps.getProperty("RELEASE_STORE_PASSWORD")
                keyAlias = localProps.getProperty("RELEASE_KEY_ALIAS")
                keyPassword = localProps.getProperty("RELEASE_KEY_PASSWORD")
            }
        }
    }

    flavorDimensions += "device"
    productFlavors {
        create("tv") {
            dimension = "device"
        }
        create("mobile") {
            dimension = "device"
            applicationIdSuffix = ".mobile"
        }
        create("fire") {
            dimension = "device"
            applicationIdSuffix = ".firetv"
        }
    }

    buildTypes {
        debug {
            isMinifyEnabled = false
        }
        release {
            // R8 + resource shrinking shave significant size off the APK and remove a chunk
            // of dead code that would otherwise slow class loading on Android TV. Rules
            // for serialization, Retrofit, Room, Media3, etc. live in proguard-rules.pro.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            signingConfig = signingConfigs.findByName("release")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    lint {
        // The Compose lint artifact bundled with the current dependency graph crashes
        // in AutoboxingStateCreationDetector while analyzing CategoriesScreen.kt.
        // Keep all other lint checks enabled until that upstream detector is fixed.
        disable += "AutoboxingStateCreation"
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

val releaseStoreFile = localProps.getProperty("RELEASE_STORE_FILE")?.takeIf { it.isNotBlank() }
val releaseSigningValues = listOf(
    releaseStoreFile,
    localProps.getProperty("RELEASE_STORE_PASSWORD")?.takeIf { it.isNotBlank() },
    localProps.getProperty("RELEASE_KEY_ALIAS")?.takeIf { it.isNotBlank() },
    localProps.getProperty("RELEASE_KEY_PASSWORD")?.takeIf { it.isNotBlank() },
)
val releaseSigningConfigured = releaseSigningValues.all { it != null } &&
    android.signingConfigs.findByName("release") != null

tasks.matching { it.name == "bundleRelease" || it.name == "assembleRelease" }.configureEach {
    doFirst {
        check(releaseSigningConfigured) {
            "Release signing is incomplete. Configure RELEASE_STORE_FILE, RELEASE_STORE_PASSWORD, " +
                "RELEASE_KEY_ALIAS, and RELEASE_KEY_PASSWORD in local.properties before building a release."
        }
        val keystore = rootProject.file(requireNotNull(releaseStoreFile))
        check(keystore.isFile) {
            "Release keystore not found at '${keystore.path}'. Check RELEASE_STORE_FILE in local.properties."
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.fromTarget("17")
        optIn.add("androidx.tv.material3.ExperimentalTvMaterial3Api")
        optIn.add("androidx.tv.foundation.ExperimentalTvFoundationApi")
    }
}

ksp {
    arg("room.schemaLocation", "$projectDir/schemas")
}

dependencies {
    implementation(project(":shared-core"))

    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.kotlinx.serialization.json)

    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.androidx.lifecycle.runtime.compose)

    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.foundation)
    implementation(libs.compose.material3)
    implementation(libs.compose.material.icons.extended)
    implementation(libs.compose.ui.tooling.preview)
    debugImplementation(libs.compose.ui.tooling)

    implementation(libs.tv.foundation)
    implementation(libs.tv.material)

    implementation(libs.media3.exoplayer)
    implementation(libs.media3.exoplayer.hls)
    implementation(libs.media3.exoplayer.dash)
    implementation(libs.media3.ui)
    implementation(libs.media3.datasource.okhttp)

    implementation(libs.room.runtime)
    implementation(libs.room.ktx)
    ksp(libs.room.compiler)

    implementation(libs.retrofit)
    implementation(libs.retrofit.kotlinx.serialization)
    implementation(libs.okhttp)
    implementation(libs.okhttp.logging)

    implementation(libs.datastore.preferences)

    implementation(libs.coil.compose)

    implementation(libs.work.runtime.ktx)

    implementation(libs.youtube.player.core)
    implementation(libs.zxing.core)

    androidTestImplementation(platform(libs.compose.bom))
    androidTestImplementation(libs.compose.ui.test.junit4)
    androidTestImplementation(libs.androidx.test.ext.junit)
    androidTestImplementation(libs.androidx.test.runner)
    debugImplementation(libs.compose.ui.test.manifest)

    testImplementation(libs.junit)
    testImplementation(libs.kotlinx.coroutines.test)
}
