plugins {
    alias(libs.plugins.kotlin.jvm)
    alias(libs.plugins.kotlin.serialization)
}

kotlin { jvmToolchain(17) }

dependencies {
    implementation(project(":adhan2"))
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")
    testImplementation(kotlin("test"))
    testImplementation("org.xerial:sqlite-jdbc:3.55.0.0")
}

// The iOS package stays the single source of the bundled data and the official KACST reference.
val iosRoot = rootProject.projectDir.parentFile.resolve("progressive")
tasks.test {
    useJUnitPlatform()
    systemProperty("waqar.ios", iosRoot.absolutePath)
    inputs.dir(iosRoot.resolve("phase-08/WaqarXcodeStarter/AppTests/Fixtures"))
    inputs.dir(iosRoot.resolve("phase-08/WaqarXcodeStarter/App/Resources/Cities"))
    inputs.dir(iosRoot.resolve("phase-08/WaqarXcodeStarter/App/Resources/Quran"))
    inputs.dir(iosRoot.resolve("phase-08/WaqarXcodeStarter/App/Resources/Audio"))
    inputs.file(iosRoot.resolveSibling("config/WAQAR_NOTIFICATION_COPY_AR.json"))
    inputs.dir(iosRoot.resolve("phase-04/Sources/WaqarAdhkarCore/Resources"))
}
