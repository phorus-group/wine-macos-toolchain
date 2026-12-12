#!/bin/bash
# Builds one host library into <stage>/hostlibs, against the host libraries already in
# $OUT/hostlibs, and copies the licence files of its source into <stage>/licences/<name>. Its dylibs
# are named by @rpath and name the other host libraries by @loader_path.
#   hostlibs.sh <name> <stage>
source "$(dirname "$0")/lib.sh"

name="$1" stage="$2"
prefix="$OUT/hostlibs"
src="$BUILD/hostlibs-src-$ARCH/$name"
host="$ARCH-apple-darwin"
[ "$ARCH" = arm64 ] && host=aarch64-apple-darwin
export CC="clang -arch $ARCH" CXX="clang++ -arch $ARCH"
export MACOSX_DEPLOYMENT_TARGET=11.0 CFLAGS="-O2 -mmacosx-version-min=11.0"
export LDFLAGS="-L$prefix/lib -Wl,-rpath,$prefix/lib -Wl,-headerpad_max_install_names"
export CPPFLAGS="-I$prefix/include" PKG_CONFIG_PATH="$prefix/lib/pkgconfig" PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig"

case "$name" in
  freetype) options=(--without-harfbuzz --without-png --without-brotli --without-bzip2 --with-zlib=yes) ;;
  gmp) options=(--enable-cxx=no) ;;
  nettle) options=(--disable-documentation --disable-openssl) ;;
  libunistring) options=() ;;
  libtasn1) options=(--disable-doc) ;;
  gnutls)
    options=(--without-p11-kit --without-idn --without-brotli --without-zstd --without-tpm --without-tpm2
      --disable-doc --disable-tests --disable-tools --disable-cxx --disable-nls --disable-guile)
    ;;
  *)
    echo "error: $name is not a host library" >&2
    exit 1
    ;;
esac

rm -rf "$src" "$BUILD/hostlibs-install-$ARCH"
mkdir -p "$src" "$prefix"
tar -xf "$(fetch "$name")" -C "$src" --strip-components 1
(cd "$src" && ./configure --prefix="$prefix" --host="$host" --disable-static ${options[@]+"${options[@]}"} \
  && make -j"$(sysctl -n hw.ncpu)" && make install DESTDIR="$BUILD/hostlibs-install-$ARCH")
mkdir -p "$stage"
mv "$BUILD/hostlibs-install-$ARCH$prefix" "$stage/hostlibs"
rm -rf "$BUILD/hostlibs-install-$ARCH"
rm -f "$stage"/hostlibs/lib/*.la "$stage/hostlibs/share/info/dir"
for pc in "$stage"/hostlibs/lib/pkgconfig/*.pc; do
  if [ -f "$pc" ]; then
    sed -i '' "/^prefix=/!s|$prefix|\${prefix}|g" "$pc"
  fi
done

for lib in "$stage"/hostlibs/lib/*.dylib; do
  [ -L "$lib" ] && continue
  install_name_tool -id "@rpath/$(basename "$(otool -D "$lib" | tail -n 1)")" "$lib"
  for dep in $(otool -L "$lib" | awk 'NR > 1 {print $1}' | grep -E "^($prefix/lib|@rpath)/"); do
    install_name_tool -change "$dep" "@loader_path/$(basename "$dep")" "$lib"
  done
  if grep -q "path $prefix/lib " < <(otool -l "$lib"); then
    install_name_tool -delete_rpath "$prefix/lib" "$lib"
  fi
done

for file in $(jq -r --arg name "$name" '.[$name] | [.licence_file // empty] + (.licence_extra // []) | .[]' "$PINS"); do
  mkdir -p "$stage/licences/$name/$(dirname "$file")"
  cp "$src/$file" "$stage/licences/$name/$file"
done
