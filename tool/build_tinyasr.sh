#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
revision=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
src=${TINYASR_SOURCE:-$root/build/tinyasr}
ndk=${ANDROID_NDK_HOME:-${ANDROID_HOME:-$HOME/Android/Sdk}/ndk/28.2.13676358}
bin="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
out="$root/android/app/src/main"
if [[ ! -d "$src/.git" ]]; then
  git clone --filter=blob:none --no-checkout --depth 1 https://github.com/dkaraush/tinyasr "$src"
  git -C "$src" fetch --filter=blob:none --depth 1 origin "$revision"
  git -C "$src" checkout "$revision" -- Cargo.toml src include LICENSE models/{en-ru-uk.tzf,hi-mr-ur.tzf,silero_vad.onnx,tinylid.bin}.gz
fi
mkdir -p "$out/assets/tinyasr"
for file in en-ru-uk.tzf.gz hi-mr-ur.tzf.gz silero_vad.onnx.gz tinylid.bin.gz; do
  test "$(git hash-object "$src/models/$file")" = "$(git -C "$src" rev-parse "$revision:models/$file")"
  cp "$src/models/$file" "$out/assets/tinyasr/"
done
cp "$src/LICENSE" "$root/assets/licenses/LICENSE"
cd "$src"
for patch in "$root/android/tinyasr/"*.patch; do
if ! git apply --reverse --check "$patch" 2>/dev/null; then git apply "$patch"; fi
done
for arch in aarch64 x86_64; do
  abi=$arch
  if [[ $arch == aarch64 ]]; then abi=arm64-v8a; fi
  target=$arch-linux-android
  cargo build --offline --lib --release --features c-api --target "$target"
  mkdir -p "$out/jniLibs/$abi"
  "$bin/${target}24-clang" -shared -O2 -Wl,-z,max-page-size=16384,--no-undefined,--exclude-libs,ALL -s -Iinclude \
    "$root/android/tinyasr/bridge.c" "target/$target/release/libtinyasr.a" \
    -ldl -lm -llog -o "$out/jniLibs/$abi/liblisten.so"
done
