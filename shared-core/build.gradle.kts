import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.kotlin.multiplatform)
    alias(libs.plugins.android.multiplatform.library)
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

    // JVM is the Linux CI test target for common code. It is not a client-platform commitment.
    jvm()

    sourceSets {
        commonTest.dependencies {
            implementation(kotlin("test"))
        }
    }
}
