allprojects {
    // 依赖解析同样挂多个仓库：官方优先，镜像/备用在后，任一仓库 429 或连不上时
    // Gradle 会继续尝试下一个，而不是整个构建失败。
    repositories {
        google()
        mavenCentral()
        maven("https://maven.aliyun.com/repository/google")
        maven("https://maven.aliyun.com/repository/public")
        maven("https://repo.huaweicloud.com/repository/maven/")
        maven("https://mirrors.cloud.tencent.com/nexus/repository/maven-public/")
        maven("https://maven-central.storage-download.googleapis.com/maven2/")
        maven("https://jitpack.io")
        // Flutter 引擎/插件产物的官方仓库
        maven("https://storage.googleapis.com/download.flutter.io")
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
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
