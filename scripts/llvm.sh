#!/bin/bash
# Builds the LLVM libraries that DXMT links into its unix library, into <stage>/llvm.
#   llvm.sh <stage>
source "$(dirname "$0")/lib.sh"

stage="$1"
src="$(checkout llvm)"
cmake -B "$BUILD/obj/llvm-$ARCH" -S "$src/llvm" \
  -DCMAKE_INSTALL_PREFIX="$stage/llvm" \
  -DCMAKE_OSX_ARCHITECTURES="$ARCH" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0 \
  -DLLVM_HOST_TRIPLE="$ARCH-apple-darwin" \
  -DLLVM_ENABLE_ASSERTIONS=On \
  -DLLVM_ENABLE_ZSTD=Off \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_CXX_FLAGS="-D_LIBCPP_KEEP_TRANSITIVE_INCLUDES_LLVM23" \
  -DLLVM_TARGETS_TO_BUILD="" \
  -DLLVM_BUILD_TOOLS=Off \
  -DLLVM_INCLUDE_BENCHMARKS=Off \
  -DLLVM_VERSION_PRINTER_SHOW_HOST_TARGET_INFO=Off \
  -G Ninja
cmake --build "$BUILD/obj/llvm-$ARCH"
cmake --install "$BUILD/obj/llvm-$ARCH"
