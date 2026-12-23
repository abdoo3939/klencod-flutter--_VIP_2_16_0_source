#!/bin/bash
export HOME=/root
export ANDROID_HOME=/opt/android-sdk
export ANDROID_SDK_ROOT=/opt/android-sdk
export ANDROID_SDK=/opt/android-sdk
export PATH=/opt/flutter/3.38.5/bin:$PATH
export JAVA_HOME=/opt/java/openjdk
export PUB_CACHE=/root/.pub-cache

/opt/flutter/3.38.5/bin/flutter "$@"