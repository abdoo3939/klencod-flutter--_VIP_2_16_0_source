#!/bin/bash
export HOME=/root
export ANDROID_HOME=/opt/android_sdk
export ANDROID_SDK_ROOT=/opt/android_sdk
export PATH=/opt/flutter/3.38.5/bin:$PATH
export JAVA_HOME=/opt/java/jdk-17.0.18+8
export PUB_CACHE=/root/.pub-cache
export ANDROID_SDK=/opt/android_sdk

export LD_PRELOAD=/opt/glibc-2.28/lib/ld-linux-x86-64.so.2

/opt/flutter/3.38.5/bin/flutter build appbundle --debug "$@"