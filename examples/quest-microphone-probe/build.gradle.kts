plugins { id("com.android.application") version "8.11.1" }

android {
  namespace = "io.github.mesmerprism.questmicprobe"
  compileSdk = 34
  defaultConfig {
    applicationId = "io.github.mesmerprism.questmicprobe"
    minSdk = 34
    targetSdk = 34
    versionCode = 1
    versionName = "0.1"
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

dependencies { testImplementation("junit:junit:4.13.2") }
