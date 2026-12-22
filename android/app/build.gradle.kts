import java.time.Duration
import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
}

// Quran text, cities, adhkar, fonts and pictures are read from the iPhone folders: one source, no copies.
val ios = rootProject.projectDir.parentFile.resolve("progressive")

// Google Play upload key: android/keystore.properties (storeFile, storePassword, keyAlias, keyPassword),
// made and kept by the owner on their own computer. It is never committed (.gitignore); without it the
// release build is simply unsigned.
val uploadKey = Properties().apply {
    val f = rootProject.file("keystore.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "com.saudux.waqar"
    compileSdk = 36
    buildToolsVersion = "36.0.0"
    defaultConfig {
        applicationId = "com.saudux.waqar"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "1.0.0"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures { compose = true }
    if (!uploadKey.isEmpty) {
        signingConfigs.create("upload") {
            storeFile = rootProject.file(uploadKey.getProperty("storeFile"))
            storePassword = uploadKey.getProperty("storePassword")
            keyAlias = uploadKey.getProperty("keyAlias")
            keyPassword = uploadKey.getProperty("keyPassword")
        }
        buildTypes.getByName("release").signingConfig = signingConfigs.getByName("upload")
    }
    sourceSets["main"].assets.directories += listOf(
        ios.resolve("phase-08/WaqarXcodeStarter/App/Resources").path,
        ios.resolve("phase-08/WaqarXcodeStarter/App/Assets.xcassets").path,
        ios.resolve("phase-04/Sources/WaqarAdhkarCore/Resources").path,
    )
    testOptions.unitTests {
        isIncludeAndroidResources = true
        all {
            it.systemProperty("roborazzi.test.record", "true")
            it.systemProperty("robolectric.pixelCopyRenderMode", "hardware")
            it.maxHeapSize = "3g"
            it.timeout.set(Duration.ofMinutes(15))
        }
    }
    // Apple-only sound files: Android gets its own converted clips in res/raw.
    androidResources { ignoreAssetsPattern = "!*.caf:!Contents.json:!AppIcon.appiconset" }
}

dependencies {
    implementation(project(":core"))
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.foundation)
    implementation(libs.compose.material3)
    implementation(libs.core.ktx)
    implementation(libs.activity.compose)
    implementation(libs.material.icons)
    implementation(libs.serialization.json)
    implementation(libs.coroutines.android)
    implementation(libs.media3.exoplayer)
    implementation(libs.media3.session)
    implementation(libs.glance.appwidget)
    testImplementation(libs.junit)
    testImplementation(libs.robolectric)
    testImplementation(libs.roborazzi)
    testImplementation(libs.roborazzi.compose)
    testImplementation(libs.compose.ui.test)
    debugImplementation(libs.compose.ui.test.manifest)
}
