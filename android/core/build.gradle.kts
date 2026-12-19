plugins {
    alias(libs.plugins.kotlin.jvm)
    alias(libs.plugins.kotlin.serialization)
}

kotlin { jvmToolchain(17) }

dependencies {
    implementation(project(":adhan2"))
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")
    testImplementation(kotlin("test"))
}

// The iOS package stays the single source of the bundled data and the official KACST reference.
val iosRoot = rootProject.projectDir.parentFile.resolve("progressive")
tasks.test {
    useJUnitPlatform()
    systemProperty("waqar.ios", iosRoot.absolutePath)
    inputs.dir(iosRoot.resolve("phase-08/WaqarXcodeStarter/AppTests/Fixtures"))
    inputs.dir(iosRoot.resolve("phase-08/WaqarXcodeStarter/App/Resources/Cities"))
}
