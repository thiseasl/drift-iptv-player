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

    // Apple device and Apple Silicon simulator targets for the native iOS/iPadOS client.
    // Export a stable framework name so Xcode can link the shared domain/parser module.
    // Native desktop targets support both Intel and Apple Silicon Macs.
    listOf(macosX64(), macosArm64()).forEach { target ->
        target.binaries.framework {
            baseName = "DriftShared"
            isStatic = true
        }
    }

    listOf(iosArm64(), iosSimulatorArm64()).forEach { target ->
        target.binaries.framework {
            baseName = "DriftShared"
            isStatic = true
        }
    }

    // JVM is the Linux CI test target for common code. It is not a client-platform commitment.
    jvm()

    sourceSets {
        commonTest.dependencies {
            implementation(kotlin("test"))
        }
    }
}
