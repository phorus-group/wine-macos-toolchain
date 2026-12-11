#!/bin/bash
# Unpacks the MoltenVK headers and library and llvm-mingw into $OUT, and for arm64 builds the
# Vulkan loader into $OUT/vulkan-loader.
source "$(dirname "$0")/lib.sh"

work="$BUILD/sdk-$ARCH"
rm -rf "$work" "$OUT/moltenvk" "$OUT/llvm-mingw"
mkdir -p "$work" "$OUT/moltenvk/lib" "$OUT/llvm-mingw"
tar -xf "$(fetch moltenvk)" -C "$work"
cp -R "$work/MoltenVK/MoltenVK/include" "$OUT/moltenvk/include"
cp "$work/MoltenVK/MoltenVK/dynamic/dylib/macOS/libMoltenVK.dylib" "$OUT/moltenvk/lib/"
tar -xJf "$(fetch llvm-mingw)" -C "$OUT/llvm-mingw" --strip-components 1

if [ "$ARCH" = arm64 ]; then
  loader="$(checkout vulkan-loader)"
  rm -rf "$OUT/vulkan-loader"
  cmake -S "$loader" -B "$work/loader" -G Ninja -DCMAKE_BUILD_TYPE=Release -DUPDATE_DEPS=ON \
    -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=26.0 -DBUILD_TESTS=OFF \
    -DCMAKE_INSTALL_PREFIX="$OUT/vulkan-loader" -DCMAKE_INSTALL_NAME_DIR=@rpath \
    -DCMAKE_C_FLAGS="-ffile-prefix-map=$HOME=/home" -DCMAKE_CXX_FLAGS="-ffile-prefix-map=$HOME=/home"
  cmake --build "$work/loader"
  cmake --install "$work/loader"
fi
