#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
ndk=${ANDROID_NDK_HOME:-${ANDROID_HOME:-$HOME/Android/Sdk}/ndk/28.2.13676358}
aar=${VOSK_AAR:-build/vosk.aar}
mkdir -p build
if ! test -f "$aar"; then
 curl -fL https://repo.maven.apache.org/maven2/com/alphacephei/vosk-android/0.3.75/vosk-android-0.3.75.aar -o "$aar"
fi
echo "ab2f8b91ac8051561aa325546b35fed9a68b36b8121bac5c6fb927525c4adfad  $aar" | sha256sum -c
for arch in aarch64 x86_64; do
 abi=${arch/aarch64/arm64-v8a}
 dir=android/app/src/main/jniLibs/$abi
 mkdir -p "$dir"
 unzip -p "$aar" "jni/$abi/libvosk.so" >"$dir/libvosk.so"
 "$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/${arch}-linux-android24-clang" -shared -O2 -s \
   -Wl,-z,max-page-size=16384,--no-undefined android/offline/vosk_jni.c -L"$dir" -lvosk -o "$dir/liblcvosk.so"
done
