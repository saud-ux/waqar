plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

// Quran text, cities, adhkar, fonts and pictures are read from the iPhone folders: one source, no copies.
val ios = rootProject.projectDir.parentFile.resolve("progressive")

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
    sourceSets["main"].assets.directories += listOf(
        ios.resolve("phase-08/WaqarXcodeStarter/App/Resources").path,
        ios.resolve("phase-08/WaqarXcodeStarter/App/Assets.xcassets").path,
    )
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
}
