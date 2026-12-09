import java.util.Base64

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services") apply false
}

if (file("google-services.json").isFile) {
    apply(plugin = "com.google.gms.google-services")
}

val keystoreBase64 = providers.environmentVariable("KEYSTORE_BASE64").orNull
val productionKeyAlias = providers.environmentVariable("KEY_ALIAS").orNull
val productionKeyPassword = providers.environmentVariable("KEY_PASSWORD").orNull
val productionStorePassword = providers.environmentVariable("STORE_PASSWORD").orNull
val productionSigning = !keystoreBase64.isNullOrBlank()

android {
    namespace = "com.danielgomezso.adne"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.danielgomezso.adne"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (productionSigning) {
            require(listOf(productionKeyAlias, productionKeyPassword, productionStorePassword).none { it.isNullOrBlank() }) {
                "Production signing requires KEY_ALIAS, KEY_PASSWORD and STORE_PASSWORD."
            }
            create("production") {
                val keystore = layout.buildDirectory.file("signing/release.jks").get().asFile
                keystore.parentFile.mkdirs()
                keystore.writeBytes(Base64.getMimeDecoder().decode(keystoreBase64))
                storeFile = keystore
                keyAlias = productionKeyAlias
                keyPassword = productionKeyPassword
                storePassword = productionStorePassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (productionSigning) "production" else "debug")
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
