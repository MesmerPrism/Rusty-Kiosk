plugins { id("com.android.application") version "8.11.1" }

val keywordEnabled = providers.gradleProperty("kioskKeywordProbe").orNull == "true"
val keywordInputs = layout.projectDirectory.dir(".keyword-inputs")
if (keywordEnabled && !keywordInputs.file("ready").asFile.isFile) {
  error("Run tools/prepare_keyword_assets.py for the offline keyword build.")
}

android {
  namespace = "io.github.mesmerprism.questmicprobe"
  compileSdk = 34
  defaultConfig {
    applicationId = "io.github.mesmerprism.questmicprobe"
    minSdk = 34
    targetSdk = 34
    versionCode = 2
    versionName = if (keywordEnabled) "0.2-keyword" else "0.2"
    if (keywordEnabled) ndk { abiFilters.add("arm64-v8a") }
  }
  sourceSets.getByName("main") {
    java.srcDir(if (keywordEnabled) "src/keyword/java" else "src/withoutKeyword/java")
    if (keywordEnabled) assets.srcDir(keywordInputs.dir("assets"))
  }
  compileOptions {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
  }
  buildTypes {
    release { isDebuggable = false }
  }
  androidComponents {
    beforeVariants(selector().withBuildType("release")) { it.enable = false }
  }
}

dependencies {
  testImplementation("junit:junit:4.13.2")
  if (keywordEnabled) {
    implementation(files(keywordInputs.file("sherpa-onnx-2.0.2.aar")))
    implementation("org.jetbrains.kotlin:kotlin-stdlib:2.2.0")
  }
}
