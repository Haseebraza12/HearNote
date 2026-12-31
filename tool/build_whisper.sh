#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
src=${WHISPER_ROOT:-$PWD/build/whisper.cpp}
ndk=${ANDROID_NDK_HOME:-${ANDROID_HOME:-$HOME/Android/Sdk}/ndk/28.2.13676358}
if [[ ! -d "$src/.git" ]]; then
 git clone --depth 1 --branch v1.8.2 https://github.com/ggml-org/whisper.cpp "$src"
fi
test "$(git -C "$src" rev-parse HEAD)" = 4979e04f5dcaccb36057e059bbaed8a2f5288315
for abi in arm64-v8a x86_64; do
 dest="build/lcwhisper-$abi"
 cmake -S android/offline -B "$dest" -G Ninja -DWHISPER_ROOT="$src" \
 -DCMAKE_TOOLCHAIN_FILE="$ndk/build/cmake/android.toolchain.cmake" \
 -DANDROID_ABI="$abi" -DANDROID_PLATFORM=android-24 -DANDROID_STL=c++_static \
 -DCMAKE_BUILD_TYPE=Release -DGGML_NATIVE=OFF -DGGML_OPENMP=OFF -DBUILD_SHARED_LIBS=OFF
 cmake --build "$dest" -j4 --target lcwhisper
 cp "$dest/liblcwhisper.so" "android/app/src/main/jniLibs/$abi/"
done
