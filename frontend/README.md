# APP-01 · 煤球运动睡眠助手双端最小工程

本目录为 iOS + Android 双端 Flutter 最小工程骨架（仅包含中性占位页面与启动测试，不包含原型演示工具、快进、样例身份、业务页面或未批准的蓝牙/健康权限）。

## 1. 锁定版本矩阵（`Q06` 初始基线）

| 组件 | 锁定版本 / 基线 | 说明 |
|---|---|---|
| Flutter | `3.50.3`（`stable`） | 通过 [Dockerfile.builder](docker/Dockerfile.builder) 锁定 |
| Dart | `3.14.3` | 随 Flutter `3.50.3` 发行 |
| Java / JDK | `OpenJDK 17` | Android Gradle 编译所需 |
| Android SDK | `compileSdk = 35` / `targetSdk = 35` / `minSdk = 24` | 容器预装 `platforms;android-35/36`、`build-tools;35.0.0/36.0.0` 与 `ndk;28.2.13676358` |
| iOS 部署目标 | `IPHONEOS_DEPLOYMENT_TARGET = 15.0` | 最低系统下限待真机验收（`Q06`）最终确认 |
| 依赖锁 | [pubspec.lock](pubspec.lock) | 已锁定正式包最小依赖，无原型或未授权 SDK |

## 2. Docker 本地构建与检查命令（方案 A）

先构建一次本地构建器镜像（如尚未构建）：

```powershell
docker build -t mochi-flutter-builder:3.50.3 -f frontend/docker/Dockerfile.builder frontend/docker
```

随后在容器中执行分析、单测与 Android Debug 构建（内含 [gradle-init-mirrors.gradle](docker/gradle-init-mirrors.gradle) 原位改写容器内 Maven 镜像 URL）：

```powershell
docker run --rm -v "${PWD}/frontend:/workspace" -v mochi_gradle_cache:/root/.gradle -w /workspace mochi-flutter-builder:3.50.3 sh -c "mkdir -p /root/.gradle/init.d && cp /workspace/docker/gradle-init-mirrors.gradle /root/.gradle/init.d/mirrors.gradle && flutter --version && flutter pub get && flutter analyze && flutter test && flutter build apk --debug"
```

## 3. 交给 `APP-04` QA 的 CI 门禁命令（本任务不修改 `.github/workflows/ci.yml`）

- **Linux (`ubuntu-latest`)**：
  - `flutter pub get`
  - `flutter analyze`
  - `flutter test`
  - `flutter build apk --debug`
- **macOS (`macos-latest`，补齐 iOS 无签名编译门禁）**：
  - `flutter pub get`
  - `flutter build ios --no-codesign`
