#!/bin/bash
# Builds FreeType and GnuTLS with the libraries GnuTLS needs into $OUT/hostlibs, as dylibs that name
# each other by @loader_path, and copies the licence files of each source into $OUT/licences.
source "$(dirname "$0")/lib.sh"

prefix="$OUT/hostlibs"
work="$BUILD/hostlibs-src-$ARCH"
done_dir="$BUILD/hostlibs-done-$ARCH"
host="$ARCH-apple-darwin"
[ "$ARCH" = arm64 ] && host=aarch64-apple-darwin
export CC="clang -arch $ARCH" CXX="clang++ -arch $ARCH"
export CFLAGS="-O2 -mmacosx-version-min=11.0" LDFLAGS="-L$prefix/lib -Wl,-headerpad_max_install_names"
export CPPFLAGS="-I$prefix/include" PKG_CONFIG_PATH="$prefix/lib/pkgconfig" PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig"

build() {
  local name="$1"; shift
  local marker
  marker="$done_dir/$name-$(pin "$name" version)"
  [ -f "$marker" ] && return 0
  rm -rf "${work:?}/$name"
  mkdir -p "$work/$name"
  tar -xf "$(fetch "$name")" -C "$work/$name" --strip-components 1
  (cd "$work/$name" && ./configure --prefix="$prefix" --host="$host" --disable-static "$@" && make -j"$(sysctl -n hw.ncpu)" && make install)
  touch "$marker"
}

mkdir -p "$prefix" "$work" "$done_dir"
build freetype --without-harfbuzz --without-png --without-brotli --without-bzip2 --with-zlib=yes
build gmp --enable-cxx=no
build nettle --disable-documentation --disable-openssl
build libunistring
build libtasn1 --disable-doc
build gnutls --without-p11-kit --without-idn \
  --without-brotli --without-zstd --without-tpm --without-tpm2 --disable-doc --disable-tests --disable-tools \
  --disable-cxx --disable-nls --disable-guile

for lib in "$prefix"/lib/*.dylib; do
  [ -L "$lib" ] && continue
  install_name_tool -id "@rpath/$(basename "$lib")" "$lib"
  for dep in $(otool -L "$lib" | awk 'NR > 1 {print $1}' | grep "^$prefix/lib/"); do
    install_name_tool -change "$dep" "@loader_path/$(basename "$dep")" "$lib"
  done
done
rm -f "$prefix"/lib/*.la

for name in freetype gmp nettle libunistring libtasn1 gnutls; do
  for file in $(jq -r --arg name "$name" '.[$name] | [.licence_file // empty] + (.licence_extra // []) | .[]' "$PINS"); do
    mkdir -p "$OUT/licences/$name/$(dirname "$file")"
    cp "$work/$name/$file" "$OUT/licences/$name/$file"
  done
done
