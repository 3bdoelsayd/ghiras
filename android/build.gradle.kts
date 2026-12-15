import com.android.build.gradle.BaseExtension
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

subprojects {
    afterEvaluate {
        if (project.hasProperty("android")) {
            val android = project.extensions.getByName("android") as BaseExtension
            
            android.compileOptions {
                sourceCompatibility = JavaVersion.VERSION_17
                targetCompatibility = JavaVersion.VERSION_17
            }
            
            if (project.plugins.hasPlugin("org.jetbrains.kotlin.android")) {
                project.tasks.withType<KotlinCompile>().configureEach {
                    compilerOptions {
                        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
                    }
                }
            }

            if (android.namespace == null) {
                android.namespace = "com.ghiras.${project.name.replace("-", "_").replace(":", "_")}"
            }

            // بلجنات قديمة (زي perfect_volume_control) بتـcompile على SDK قديم،
            // وده بيوقف verifyReleaseResources بـ
            // "resource android:attr/lStar not found". بنرفع الـcompileSdk
            // بتاعها لـ36 بدل ما نعدّل الباكدج نفسه.
            val pluginSdk = android.compileSdkVersion?.removePrefix("android-")?.toIntOrNull() ?: 0
            if (pluginSdk in 1..35) {
                android.compileSdkVersion(36)
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
