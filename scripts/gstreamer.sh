#!/bin/bash
source "$(dirname "$0")/lib.sh"

stage="$1"
src="$BUILD/gstreamer-src-$ARCH"
work="$BUILD/obj/gstreamer-$ARCH"
install="$BUILD/gstreamer-install-$ARCH"
floor=26.0

plugins="coreelements playback typefindfunctions pbtypes audioconvert audioresample videoconvertscale
deinterlace videofilter isomp4 avi matroska mpegpsdemux wavparse id3demux asf audioparsers videoparsersbad
libav applemedia osxaudio"
decoders="wmav1 wmav2 wmapro wmavoice wmalossless wmv1 wmv2 wmv3 vc1 msmpeg4v1 msmpeg4v2 msmpeg4v3
mpeg4 h263 mpeg1video mpeg2video vp8 vp9 indeo2 indeo3 indeo4 indeo5 cinepak mjpeg mp1 mp2 mp3
ac3 flac vorbis opus adpcm_ms adpcm_ima_wav pcm_alaw pcm_mulaw pcm_s8 pcm_u8 pcm_s16le pcm_s16be
pcm_u16le pcm_u16be pcm_s24le pcm_s24be pcm_u24le pcm_u24be pcm_s32le pcm_s32be pcm_u32le pcm_u32be
pcm_f32le pcm_f32be pcm_f64le pcm_f64be"
parsers="h263 vc1 mpegaudio mpeg4video mpegvideo ac3 vp8 vp9"
filters="vp9_superframe_split"

rm -rf "$src" "$work" "$install"
mkdir -p "$src/subprojects/packagecache" "$src/subprojects/FFmpeg" "$work"
tar -xf "$(fetch gstreamer)" -C "$src" --strip-components 1
tar -xf "$(fetch ffmpeg)" -C "$src/subprojects/FFmpeg" --strip-components 1
for wrap in glib libffi pcre2 proxy-libintl; do
  file="$(sed -n 's/^source_filename = //p' "$src/subprojects/$wrap.wrap")"
  sha="$(sed -n 's/^source_hash = //p' "$src/subprojects/$wrap.wrap")"
  if [ "$sha" != "$(pin "$wrap" sha256)" ]; then
    echo "error: GStreamer $(pin gstreamer version) wants $wrap with SHA-256 $sha, pins.json has another" >&2
    exit 1
  fi
  cp "$(fetch "$wrap")" "$src/subprojects/packagecache/$file"
  patch="$(sed -n 's/^patch_filename = //p' "$src/subprojects/$wrap.wrap")"
  if [ -n "$patch" ]; then
    if [ "$(sed -n 's/^patch_hash = //p' "$src/subprojects/$wrap.wrap")" != "$(pin "$wrap-meson" sha256)" ]; then
      echo "error: GStreamer $(pin gstreamer version) wants the meson files of $wrap with another SHA-256 than $wrap-meson in pins.json" >&2
      exit 1
    fi
    cp "$(fetch "$wrap-meson")" "$src/subprojects/packagecache/$patch"
  fi
done

meson="$(command -v meson)" ninja="$(command -v ninja)"
export NINJA="$ninja"
path="/usr/bin:/bin:/usr/sbin:/sbin"
if [ "$ARCH" = x86_64 ]; then
  rm -rf "$BUILD/nasm"
  mkdir -p "$BUILD/nasm"
  tar -xf "$(fetch nasm)" -C "$BUILD/nasm" --strip-components 1
  (cd "$BUILD/nasm" && ./configure > /dev/null && make -j"$(sysctl -n hw.ncpu)" nasm > /dev/null)
  path="$BUILD/nasm:$path"
fi

flags="'-arch', '$ARCH', '-mmacosx-version-min=$floor'"
cat > "$work/native.ini" <<NATIVE
[binaries]
c = '/usr/bin/clang'
cpp = '/usr/bin/clang++'
objc = '/usr/bin/clang'
objcpp = '/usr/bin/clang++'
cmake = 'false'

[built-in options]
c_args = [$flags, '-ffile-prefix-map=$HOME=/home']
cpp_args = [$flags, '-ffile-prefix-map=$HOME=/home']
objc_args = [$flags, '-ffile-prefix-map=$HOME=/home']
objcpp_args = [$flags, '-ffile-prefix-map=$HOME=/home']
c_link_args = [$flags, '-Wl,-headerpad_max_install_names']
cpp_link_args = [$flags, '-Wl,-headerpad_max_install_names']
objc_link_args = [$flags, '-Wl,-headerpad_max_install_names']
objcpp_link_args = [$flags, '-Wl,-headerpad_max_install_names']
NATIVE

options=(--buildtype=release --default-library=shared --prefix="$install" --libdir=lib
  --force-fallback-for=intl -Dproxy-libintl:default_library=static -Dauto_features=disabled
  -Dbase=enabled -Dgood=enabled -Dugly=enabled -Dbad=enabled -Dlibav=enabled
  -Dgpl=disabled -Dnls=disabled -Dtools=disabled -Dtests=disabled -Dexamples=disabled -Ddoc=disabled
  -Dintrospection=disabled -Dorc=disabled -Dpython=disabled -Dges=disabled -Drtsp_server=disabled
  -Ddevtools=disabled -Dlibnice=disabled -Dtls=disabled -Dgst-examples=disabled
  -Dbuild-tools-source=system -Dgstreamer:gst_parse=false -Dgstreamer:check=enabled -Dglib:tests=false
  -Dgst-plugins-base:gl=enabled -Dgst-plugins-base:gl_api=opengl -Dgst-plugins-base:gl_platform=cgl
  -Dgst-plugins-base:gl_winsys=cocoa -Dgst-plugins-bad:gl=enabled
  -DFFmpeg:gpl=disabled -DFFmpeg:version3=disabled -DFFmpeg:nonfree=disabled -DFFmpeg:programs=disabled
  -DFFmpeg:network=disabled -DFFmpeg:devices=disabled -DFFmpeg:avdevice=disabled -DFFmpeg:postproc=disabled
  -DFFmpeg:swscale=disabled -DFFmpeg:swresample=enabled -DFFmpeg:hwaccels=disabled -DFFmpeg:pthreads=enabled)
for option in base:playback base:typefind base:pbtypes base:audioconvert base:audioresample base:videoconvertscale \
  good:deinterlace good:videofilter good:isomp4 good:avi good:matroska good:wavparse good:id3demux \
  good:audioparsers good:osxaudio ugly:asfdemux bad:videoparsers bad:mpegdemux bad:applemedia; do
  options+=("-Dgst-plugins-$option=enabled")
done
for name in $decoders; do options+=("-DFFmpeg:${name}_decoder=enabled"); done
for name in $parsers; do options+=("-DFFmpeg:${name}_parser=enabled"); done
for name in $filters; do options+=("-DFFmpeg:${name}_bsf=enabled"); done

(
  unset CC CXX OBJC OBJCXX CFLAGS CXXFLAGS OBJCFLAGS CPPFLAGS LDFLAGS PKG_CONFIG_PATH
  export PKG_CONFIG_LIBDIR='' MACOSX_DEPLOYMENT_TARGET="$floor" PATH="$path"
  "$meson" setup "$work/build" "$src" --native-file "$work/native.ini" --wrap-mode=nodownload "${options[@]}"
  "$ninja" -C "$work/build"
  "$ninja" -C "$work/build" install > /dev/null
)

outside="$("$ninja" -C "$work/build" -t deps | awk '/^ / {print $1}' | grep -E '^(/usr/local|/opt/homebrew)/' | sort -u || true)"
if [ -n "$outside" ]; then
  echo "error: GStreamer was compiled with headers of Homebrew: $outside" >&2
  exit 1
fi
if ! grep -qxF '#define FFMPEG_LICENSE "LGPL version 2.1 or later"' "$work/build/subprojects/FFmpeg/config.h"; then
  echo "error: FFmpeg is not LGPL 2.1 or later: $(grep FFMPEG_LICENSE "$work/build/subprojects/FFmpeg/config.h")" >&2
  exit 1
fi
components="$work/build/subprojects/FFmpeg/config_components.h"
for name in $decoders; do
  grep -qx "#define CONFIG_$(tr '[:lower:]' '[:upper:]' <<< "$name")_DECODER 1" "$components" || {
    echo "error: FFmpeg was built without the $name decoder" >&2
    exit 1
  }
done
for name in h264 hevc aac; do
  if grep -qx "#define CONFIG_$(tr '[:lower:]' '[:upper:]' <<< "$name")_DECODER 1" "$components"; then
    echo "error: FFmpeg has a $name decoder, macOS decodes it" >&2
    exit 1
  fi
done

out="$stage/hostlibs"
mkdir -p "$out/lib/gstreamer-1.0" "$out/lib/pkgconfig" "$out/lib/glib-2.0"
queue=()
for name in $plugins; do
  cp "$install/lib/gstreamer-1.0/libgst$name.dylib" "$out/lib/gstreamer-1.0/"
  queue+=("$install/lib/gstreamer-1.0/libgst$name.dylib")
done
for name in gstreamer-1.0 gstvideo-1.0 gstaudio-1.0 gsttag-1.0; do
  queue+=("$(realpath "$install/lib/lib$name.dylib")")
done
while [ "${#queue[@]}" -gt 0 ]; do
  file="${queue[0]}"
  queue=("${queue[@]:1}")
  if [ "$(dirname "$file")" = "$install/lib" ]; then
    [ -f "$out/lib/$(basename "$file")" ] && continue
    cp "$file" "$out/lib/"
  fi
  for dep in $(otool -L "$file" | awk 'NR > 1 {print $1}' | grep -vE '^(/usr/lib|/System)/'); do
    name="$(basename "$dep")"
    [ "$name" = "$(basename "$file")" ] && continue
    if [ ! -f "$install/lib/$name" ]; then
      echo "error: $file needs $dep, which the build does not have" >&2
      exit 1
    fi
    [ -f "$out/lib/$name" ] || queue+=("$install/lib/$name")
  done
done
for link in "$install"/lib/*.dylib; do
  if [ -L "$link" ] && [ -f "$out/lib/$(readlink "$link")" ]; then ln -s "$(readlink "$link")" "$out/lib/$(basename "$link")"; fi
done

relink() {
  local file="$1" id="$2" prefix="$3" dep path
  chmod u+w "$file"
  for dep in $(otool -L "$file" | awk 'NR > 1 {print $1}' | grep -vE '^(/usr/lib|/System)/'); do
    [ "$(basename "$dep")" = "$(basename "$file")" ] || install_name_tool -change "$dep" "$prefix$(basename "$dep")" "$file"
  done
  install_name_tool -id "$id" "$file"
  for path in $(otool -l "$file" | awk '$1 == "cmd" {r = ($2 == "LC_RPATH")} r && $1 == "path" {print $2}'); do
    install_name_tool -delete_rpath "$path" "$file"
  done
  strip -S "$file"
  codesign -f -s - "$file"
}
for lib in "$out"/lib/*.dylib; do
  [ -L "$lib" ] || relink "$lib" "@loader_path/../../$(basename "$lib")" @loader_path/
done
for lib in "$out"/lib/gstreamer-1.0/*.dylib; do
  relink "$lib" "@loader_path/$(basename "$lib")" @loader_path/../
done

cp -R "$install/include" "$out/"
cp -R "$install/lib/glib-2.0/include" "$out/lib/glib-2.0/"
for pc in "$install"/lib/pkgconfig/*.pc; do
  sed -E -e "s|$install|\${prefix}|g" -e 's|^prefix=.*|prefix=/hostlibs|' -e '/^Libs/s| -Wl,-rpath,[^ ]*||g' \
    -e '/^Libs/s/ -lintl( |$)/\1/g' "$pc" > "$out/lib/pkgconfig/$(basename "$pc")"
done

licence() {
  local name="$1" from="$2" file
  for file in $(jq -r --arg name "$name" '.[$name] | [.licence_file // empty] + (.licence_extra // []) | .[]' "$PINS"); do
    mkdir -p "$stage/licences/$name/$(dirname "$file")"
    cp "$from/$file" "$stage/licences/$name/$file"
  done
}
licence gstreamer "$src"
licence ffmpeg "$src/subprojects/FFmpeg"
for wrap in glib libffi pcre2 proxy-libintl; do
  licence "$wrap" "$src/subprojects/$(sed -n 's/^directory = //p' "$src/subprojects/$wrap.wrap")"
done
