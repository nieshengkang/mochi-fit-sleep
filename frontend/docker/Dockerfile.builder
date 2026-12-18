FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive \
    JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64 \
    ANDROID_SDK_ROOT=/opt/android-sdk \
    ANDROID_HOME=/opt/android-sdk \
    FLUTTER_HOME=/opt/flutter \
    PUB_HOSTED_URL=https://pub.flutter-io.cn \
    FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
    PATH=/opt/flutter/bin:/opt/android-sdk/cmdline-tools/latest/bin:/opt/android-sdk/platform-tools:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

RUN sed -i 's|archive.ubuntu.com|mirrors.tuna.tsinghua.edu.cn|g; s|security.ubuntu.com|mirrors.tuna.tsinghua.edu.cn|g' /etc/apt/sources.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        git \
        unzip \
        xz-utils \
        zip \
        openjdk-17-jdk-headless \
        libglu1-mesa \
    && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /opt/android-sdk/cmdline-tools /opt/android-sdk/platforms /opt/android-sdk/build-tools \
    && curl -fsSL --retry 3 -o /tmp/cmdline-tools.zip https://mirrors.cloud.tencent.com/AndroidSDK/commandlinetools-linux-11076708_latest.zip \
    && unzip -q /tmp/cmdline-tools.zip -d /tmp/cmdline-extract \
    && mv /tmp/cmdline-extract/cmdline-tools /opt/android-sdk/cmdline-tools/latest \
    && rm -rf /tmp/cmdline-tools.zip /tmp/cmdline-extract \
    && curl -fsSL --retry 3 -o /tmp/platform-tools.zip https://mirrors.cloud.tencent.com/AndroidSDK/platform-tools_r37.0.4-linux.zip \
    && unzip -q /tmp/platform-tools.zip -d /opt/android-sdk \
    && rm -f /tmp/platform-tools.zip \
    && curl -fsSL --retry 3 -o /tmp/platform-35.zip https://mirrors.cloud.tencent.com/AndroidSDK/platform-35_r02.zip \
    && unzip -q /tmp/platform-35.zip -d /tmp/p35 \
    && mv /tmp/p35/* /opt/android-sdk/platforms/android-35 \
    && rm -rf /tmp/platform-35.zip /tmp/p35 \
    && curl -fsSL --retry 3 -o /tmp/build-tools-35.zip https://mirrors.cloud.tencent.com/AndroidSDK/build-tools_r35_linux.zip \
    && unzip -q /tmp/build-tools-35.zip -d /tmp/bt35 \
    && mv /tmp/bt35/* /opt/android-sdk/build-tools/35.0.0 \
    && rm -rf /tmp/build-tools-35.zip /tmp/bt35 \
    && (yes || true) | sdkmanager --sdk_root=/opt/android-sdk --licenses >/dev/null

RUN curl -fsSL --retry 3 -o /tmp/flutter.tar.xz https://storage.flutter-io.cn/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.3-stable.tar.xz \
    && tar -xf /tmp/flutter.tar.xz -C /opt \
    && rm -f /tmp/flutter.tar.xz \
    && git config --system --add safe.directory '*' \
    && flutter config --no-analytics --enable-android --enable-ios \
    && flutter precache --android \
    && flutter --version

RUN mkdir -p /opt/android-sdk/ndk \
    && curl -fsSL --retry 3 -o /tmp/ndk28.zip https://mirrors.cloud.tencent.com/AndroidSDK/android-ndk-r28c-linux.zip \
    && unzip -q /tmp/ndk28.zip -d /tmp/ndk-extract \
    && mv /tmp/ndk-extract/* /opt/android-sdk/ndk/28.2.13676358 \
    && rm -rf /tmp/ndk28.zip /tmp/ndk-extract

RUN curl -fsSL --retry 3 -o /tmp/build-tools-36.zip https://mirrors.cloud.tencent.com/AndroidSDK/build-tools_r36_linux.zip \
    && unzip -q /tmp/build-tools-36.zip -d /tmp/bt36 \
    && mv /tmp/bt36/* /opt/android-sdk/build-tools/36.0.0 \
    && rm -rf /tmp/build-tools-36.zip /tmp/bt36 \
    && curl -fsSL --retry 3 -o /tmp/platform-36.zip https://mirrors.cloud.tencent.com/AndroidSDK/platform-36_r02.zip \
    && unzip -q /tmp/platform-36.zip -d /tmp/p36 \
    && mv /tmp/p36/* /opt/android-sdk/platforms/android-36 \
    && rm -rf /tmp/platform-36.zip /tmp/p36
