# APP-01 验证记录 · 双端最小工程（方案 A · Docker 容器构建）

- **日期**：2026-12-18
- **分支 / Worktree**：`feat/APP-01-dual-platform-scaffold`（`F:\chongwu\wt-app-01`）
- **范围**：仅新增 `frontend/**` Flutter iOS + Android 最小工程骨架与容器化构建工具链；未修改 `.github/workflows/ci.yml`、后端、契约或保护基线。

## 1. 已锁定版本矩阵（`Q06` 初始基线）

- **Flutter / Dart**：`Flutter 3.50.3`（`stable`）/ `Dart 3.14.3`
- **构建容器**：`mochi-flutter-builder:3.50.3`（`Ubuntu 22.04` + `OpenJDK 17` + `platforms;android-35/36` + `build-tools;35.0.0/36.0.0` + `ndk;28.2.13676358`）
- **Android 工程基线**：`compileSdk = 35`、`targetSdk = 35`、`minSdk = 24`（`org.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=512m`）
- **iOS 工程基线**：`IPHONEOS_DEPLOYMENT_TARGET = 15.0`
- **依赖锁**：`frontend/pubspec.lock`（仅 `flutter`、`material_ui: ^1.1.0`、`cupertino_icons: ^1.0.8`、`flutter_test`、`flutter_lints: ^6.0.0`）

## 2. 已通过的 Docker Linux 容器实测（Android 单端）

```powershell
docker build -t mochi-flutter-builder:3.50.3 -f frontend/docker/Dockerfile.builder frontend/docker
docker run --rm -v "${PWD}/frontend:/workspace" -v mochi_gradle_cache:/root/.gradle -w /workspace mochi-flutter-builder:3.50.3 sh -c "set -e; mkdir -p /root/.gradle/init.d; cp /workspace/docker/gradle-init-mirrors.gradle /root/.gradle/init.d/mirrors.gradle; flutter --version; flutter pub get; flutter analyze; flutter test; flutter pub deps --style=compact; flutter build apk --debug; ls -lh build/app/outputs/flutter-apk/app-debug.apk; rm -rf build .dart_tool android/.gradle"
```

- `flutter pub get`：依赖解析与 `pubspec.lock` 锁定通过；
- `flutter analyze`：**`No issues found! (ran in 14.6s)`**；
- `flutter test`：**`00:00 +1: All tests passed!`**（验证 `MochiFitSleepApp` 中性占位渲染且无计数器/演示控件）；
- `flutter build apk --debug`：**`✓ Built build/app/outputs/flutter-apk/app-debug.apk`**（耗时 `384.2s`，APK 实测大小 **`151M`**，构建验证后已清理 `build/` 与 `.dart_tool/`）；
- **依赖与正式包隔离扫描**：扫描 `pubspec.yaml`、`pubspec.lock`、`lib/main.dart`、`test/widget_test.dart`、`AndroidManifest.xml`、`ios/Runner/Info.plist`，**`hits=[]`**（零 `prototype/` 引用、零演示/快进/样例身份、零未授权蓝牙/健康/定位权限与 SDK）。

## 3. 未在本机执行的项（明确不标双端通过）

- **iOS 构建未在本机执行**：Windows + Linux Docker 容器无法运行 macOS/Xcode，未执行 `flutter build ios --no-codesign`；
- 按已批准 `GW` 方案，已将 `flutter pub get` + `flutter build ios --no-codesign` 命令写明在 [frontend/README.md](../../../../frontend/README.md)，待 `APP-04` QA 在 `.github/workflows/ci.yml` 的 `macos-latest` 跑通后补齐双端编译门禁；
- **当前结论（合入远端 CI 前）**：仅单端 Android 已通过容器构建与单测验收，双端编译门禁待远端 CI 补齐。

## 4. 远端 GitHub Actions 全量 CI 实测（补齐 macOS iOS 无签名编译）

- **PR `#1` 合入**：[PR #1](https://github.com/nieshengkang/mochi-fit-sleep/pull/1) 已于 `2026-12-18` 合入 `origin/develop`（合入提交 `0e973b9`），远端临时分支 `feat/wave1-develop-sync` 已删除；
- **PR 路径实测（Run `#50303460139` · 提交 `96654f7`）**：[运行记录](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/50303460139) 全部 7 项作业通过，其中 `frontend-android`（`3m42s`：`flutter analyze`、`flutter test`、`flutter build apk --debug`）与 `frontend-ios-unsigned`（`macos-latest`，`3m37s`：`flutter build ios --no-codesign`）均 `pass`；
- **`develop` `push` 路径实测（Run `#50306303758` · 提交 `0e973b9`）**：[运行记录](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/50306303758) 中 `frontend-android`（`5m12s`）与 `frontend-ios-unsigned`（`macos-latest`，`3m37s`）再次 `success`；
- **更新结论**：`APP-01` 双端最小工程骨架的分析、Widget 单测、Android Debug APK 构建与 macOS `flutter build ios --no-codesign` 无签名编译均已获实证通过（转为 `DONE`）；真机 BLE 心率/消耗（`GH`）、15/30/60 分钟锁屏音频中断（`Q01`）、真实微信/密码/Apple 登录及注销 SLA（`GI`/`Q02`）与生产部署仍未执行。
