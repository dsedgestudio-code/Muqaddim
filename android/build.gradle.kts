allprojects {
    repositories {
        google()
        mavenCentral()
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

    // ⚠️ REGISTERED HERE, BEFORE THE `evaluationDependsOn(":app")` BLOCK BELOW.
    //
    // That block forces every subproject to evaluate. An `afterEvaluate` added
    // after it therefore arrives too late and Gradle refuses outright:
    //
    //     Cannot run Project.afterEvaluate(Action) when the project is
    //     already evaluated.
    //
    // See the note below for why the namespace has to be supplied at all.
    afterEvaluate {
        extensions.findByName("android")?.let { ext ->
            val getter = ext.javaClass.methods
                .firstOrNull { it.name == "getNamespace" && it.parameterCount == 0 }
            val setter = ext.javaClass.methods
                .firstOrNull { it.name == "setNamespace" && it.parameterCount == 1 }
            if (getter?.invoke(ext) == null && setter != null) {
                setter.invoke(ext, project.group.toString())
            }
        }

        // ⚠️ AND THE SECOND HALF OF THE SAME PROBLEM.
        //
        // With the namespace supplied, `flutter_qiblah` then failed with:
        //
        //     Inconsistent JVM-target compatibility detected for tasks
        //     'compileReleaseJavaWithJavac' (1.8) and 'compileReleaseKotlin' (21)
        //
        // An old plugin pins no JVM target, so Java falls back to 1.8 while
        // Kotlin takes the toolchain default — and Gradle refuses to link two
        // halves of one module built for different JVMs.
        //
        // Both are pinned to 17, which is what `app/build.gradle.kts` already
        // uses. Applied to every subproject rather than to the one that broke:
        // this is a property of building old plugins with a new toolchain, and
        // the next unmaintained dependency will do exactly the same thing.
        // ⚠️ SET ON `android.compileOptions`, NOT ON THE JavaCompile TASKS.
        //
        // Configuring the tasks directly looks equivalent and is not: AGP
        // writes Java compatibility onto every variant's compile task from
        // `android.compileOptions`, after this block runs, so a task-level
        // setting is simply overwritten. The first attempt did exactly that
        // and the build still failed with Java at 1.8 while Kotlin had
        // correctly moved to 17.
        extensions.findByName("android")?.let { ext ->
            val options = ext.javaClass.methods
                .firstOrNull { it.name == "getCompileOptions" && it.parameterCount == 0 }
                ?.invoke(ext)
            if (options != null) {
                for (name in listOf("setSourceCompatibility", "setTargetCompatibility")) {
                    options.javaClass.methods
                        .firstOrNull { it.name == name && it.parameterCount == 1 }
                        ?.invoke(options, JavaVersion.VERSION_17)
                }
            }
        }
        tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>()
            .configureEach {
                compilerOptions.jvmTarget.set(
                    org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17,
                )
            }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

// ⚠️ WHY A NAMESPACE IS SUPPLIED FOR PLUGINS (see the block above).
//
// Android Gradle Plugin 8 requires every library module to declare a
// `namespace`. Plugins published before that requirement set the old
// `package` attribute in their AndroidManifest instead, and the build dies
// during configuration:
//
//     Could not create an instance of type ...LibraryVariantBuilderImpl
//     > Namespace not specified ... flutter_qiblah-2.2.1/android/build.gradle
//
// `flutter_qiblah` 2.2.1 is the one that trips it here. The obvious fix is to
// upgrade — but the fixed release is 3.x, a major version, and the only thing
// that needs fixing is a build-file field. Bumping a major version of the
// compass library to satisfy a Gradle requirement risks the Qibla screen for
// no gain.
//
// It changes nothing the app does; it fills in a field the plugin author has
// not yet added. Delete it once every dependency declares its own.

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
