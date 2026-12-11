#!/bin/bash
# Unpacks the MoltenVK headers and library into <stage>/moltenvk or llvm-mingw into
# <stage>/llvm-mingw, or builds the Vulkan loader into <stage>/vulkan-loader.
#   sdk.sh <moltenvk|llvm-mingw|vulkan-loader> <stage>
source "$(dirname "$0")/lib.sh"

name="$1" stage="$2"
work="$BUILD/sdk-$ARCH/$name"
rm -rf "$work"
mkdir -p "$work" "$stage"
case "$name" in
  moltenvk)
    mkdir -p "$stage/moltenvk/lib"
    tar -xf "$(fetch moltenvk)" -C "$work"
    cp -R "$work/MoltenVK/MoltenVK/include" "$stage/moltenvk/include"
    cp "$work/MoltenVK/MoltenVK/dynamic/dylib/macOS/libMoltenVK.dylib" "$stage/moltenvk/lib/"
    ;;
  llvm-mingw)
    mkdir -p "$stage/llvm-mingw"
    tar -xJf "$(fetch llvm-mingw)" -C "$stage/llvm-mingw" --strip-components 1
    ;;
  vulkan-loader)
    loader="$(checkout vulkan-loader)"
    cmake -S "$loader" -B "$work/loader" -G Ninja -DCMAKE_BUILD_TYPE=Release -DUPDATE_DEPS=ON \
      -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=26.0 -DBUILD_TESTS=OFF \
      -DCMAKE_INSTALL_PREFIX="$stage/vulkan-loader" -DCMAKE_INSTALL_NAME_DIR=@rpath \
      -DCMAKE_C_FLAGS="-ffile-prefix-map=$HOME=/home" -DCMAKE_CXX_FLAGS="-ffile-prefix-map=$HOME=/home"
    cmake --build "$work/loader"
    cmake --install "$work/loader"
    ;;
  *)
    echo "error: $name is not a piece of sdk.sh" >&2
    exit 1
    ;;
esac
