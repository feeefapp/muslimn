import javax.inject.Inject
import org.gradle.process.ExecOperations

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "org.feeef.deen"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications needs java.time on older Android versions.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "org.feeef.deen"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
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
}

// The Rust core (deen-bridge) as libdeen_bridge.so for each ABI, built by cargo with the NDK's clang
// as linker and packed under lib/<abi>/. Debug builds trust the public development key (`dev-key`)
// so they accept the dev-signed pack that `make app-pack` bundles; every other build type is a
// release build without it and verifies against the release key only.
abstract class BuildDeenBridge @Inject constructor(private val exec: ExecOperations) : DefaultTask() {
    @get:Input abstract val release: Property<Boolean>
    @get:Input abstract val api: Property<Int>
    @get:Internal abstract val workspace: DirectoryProperty
    @get:Internal abstract val ndk: DirectoryProperty
    @get:OutputDirectory abstract val outputDir: DirectoryProperty

    init {
        // cargo knows what is up to date, so Gradle always asks it.
        outputs.upToDateWhen { false }
    }

    @TaskAction
    fun build() {
        val host = System.getProperty("os.name").lowercase().let {
            when {
                it.contains("mac") -> "darwin-x86_64"
                it.contains("win") -> "windows-x86_64"
                else -> "linux-x86_64"
            }
        }
        val bin = ndk.get().dir("toolchains/llvm/prebuilt/$host/bin").asFile
        val abis = mapOf(
            "arm64-v8a" to Pair("aarch64-linux-android", "aarch64-linux-android"),
            "armeabi-v7a" to Pair("armv7-linux-androideabi", "armv7a-linux-androideabi"),
            "x86_64" to Pair("x86_64-linux-android", "x86_64-linux-android"),
        )
        for ((abi, names) in abis) {
            val (triple, clang) = names
            val linker = File(bin, "$clang${api.get()}-clang").absolutePath
            val underscored = triple.replace('-', '_')
            val args = mutableListOf(
                "cargo", "build", "--manifest-path", workspace.get().file("Cargo.toml").asFile.absolutePath,
                "-p", "deen-bridge", "--locked", "--target", triple,
            )
            if (release.get()) args.add("--release") else args.addAll(listOf("--features", "dev-key"))
            exec.exec {
                commandLine(args)
                environment("PATH", System.getenv("HOME") + "/.cargo/bin:" + System.getenv("PATH"))
                environment("CARGO_TARGET_${triple.uppercase().replace('-', '_')}_LINKER", linker)
                environment("CC_$underscored", linker)
                environment("AR_$underscored", File(bin, "llvm-ar").absolutePath)
            }
            val built = workspace.get().file("target/$triple/${if (release.get()) "release" else "debug"}/libdeen_bridge.so").asFile
            val dest = outputDir.get().dir(abi).asFile
            dest.mkdirs()
            built.copyTo(File(dest, "libdeen_bridge.so"), overwrite = true)
        }
    }
}

androidComponents {
    onVariants { variant ->
        val task = tasks.register<BuildDeenBridge>("buildDeenBridge${variant.name.replaceFirstChar { it.uppercase() }}") {
            release.set(variant.buildType != "debug")
            api.set(variant.minSdk.apiLevel)
            workspace.set(layout.projectDirectory.dir("../../.."))
            ndk.set(androidComponents.sdkComponents.ndkDirectory)
        }
        variant.sources.jniLibs?.addGeneratedSourceDirectory(task, BuildDeenBridge::outputDir)
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
