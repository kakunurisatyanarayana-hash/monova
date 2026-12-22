// Google services plugin for Firebase. Declared here and applied only in the app module, when google-services.json exists.
plugins {
    id("com.google.gms.google-services") version "4.6.0" apply false
    id("com.google.firebase.crashlytics") version "3.0.8" apply false
}

allprojects {
    repositories {
        google()
        // Flutter engine artifacts come from the Flutter plugin repository.
        // A Maven Central rate limit must not block ABI-specific releases.
        mavenCentral {
            content { excludeGroup("io.flutter") }
        }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    // file_picker 11 skips KGP on AGP 9 even when built-in Kotlin is disabled.
    // Compile its Kotlin sources under the same compatibility mode as this app.
    if (name == "file_picker" && providers.gradleProperty("android.builtInKotlin").orNull == "false") {
        pluginManager.withPlugin("com.android.library") {
            pluginManager.apply("org.jetbrains.kotlin.android")
            // file_picker sets Java 17 but skips its own Kotlin block under AGP 9.
            tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
                compilerOptions.jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
