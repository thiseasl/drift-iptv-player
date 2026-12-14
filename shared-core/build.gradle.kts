import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.kotlin.multiplatform)
    alias(libs.plugins.android.multiplatform.library)
}

// Use the Node.js runtime supplied by the CI/developer machine. This avoids
// Gradle's legacy Node distribution repository, which conflicts with the
// repository-centralization policy configured in settings.gradle.kts.
project.plugins.withType<org.jetbrains.kotlin.gradle.targets.js.nodejs.NodeJsPlugin> {
    project.extensions.getByType(
        org.jetbrains.kotlin.gradle.targets.js.nodejs.NodeJsEnvSpec::class.java,
    ).download = false
}

kotlin {
    android {
        namespace = "com.drift.iptvplayer.shared"
        compileSdk = 36
        minSdk = 29
        compilerOptions {
            jvmTarget.set(JvmTarget.fromTarget("17"))
        }
    }

    // Apple device and Apple Silicon simulator targets for the future native iOS/iPadOS client.
    iosArm64()
    iosSimulatorArm64()

    // A JS target is useful for validating portable domain code and may support
    // selected web-oriented clients. It does not imply Roku/vendor-TV compatibility.
    js {
        nodejs()
    }

    sourceSets {
        commonTest.dependencies {
            implementation(kotlin("test"))
        }
    }
}
