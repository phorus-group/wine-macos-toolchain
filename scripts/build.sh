#!/bin/bash
# Builds the pieces of pieces.json for $ARCH into $OUT and packs each one into
# $DIST/<piece>-<arch>.tar.xz, with the manifest $DIST/toolchain-<arch>.json.
#
# A piece's key is the SHA-256 of its build inputs: the architecture, its pins.json entries, the
# SHA-256 of its files, the keys of the pieces it is built against and, for a piece marked macos in
# pieces.json, the major macOS version of the machine that builds it. With $PREVIOUS set to the
# manifest of an earlier release, as a path or a URL, a piece whose key is the same in that manifest
# is copied from the folder of that manifest, and only the others are built.
source "$(dirname "$0")/lib.sh"

version="${RELEASE_VERSION:-local}"
commit="$(git -C "$ROOT" rev-parse HEAD 2> /dev/null || echo unknown)"
stages="$BUILD/stages-$ARCH"
previous="$BUILD/previous-$ARCH"
manifest="$BUILD/manifest-$ARCH.json"
rm -rf "$OUT" "$DIST" "$stages" "$previous"
mkdir -p "$OUT" "$DIST" "$stages" "$previous"

previous_manifest="$previous/toolchain-$ARCH.json"
case "${PREVIOUS:-}" in
  "") echo '{"pieces": {}}' > "$previous_manifest" ;;
  http://* | https://* | file://*) curl -fsSL --retry 3 -o "$previous_manifest" "$PREVIOUS" ;;
  *) cp "$PREVIOUS" "$previous_manifest" ;;
esac
if [ "$(jq -r '.arch // empty' "$previous_manifest")" != "" ] && [ "$(jq -r .arch "$previous_manifest")" != "$ARCH" ]; then
  echo "error: $PREVIOUS is the manifest of $(jq -r .arch "$previous_manifest"), not $ARCH" >&2
  exit 1
fi

copy_previous() {
  local file="$1" sha="$2" actual
  case "$PREVIOUS" in
    http://* | https://* | file://*) curl -fsSL --retry 3 -o "$DIST/$file" "${PREVIOUS%/*}/$file" ;;
    *) cp "$(dirname "$PREVIOUS")/$file" "$DIST/$file" ;;
  esac
  actual="$(shasum -a 256 "$DIST/$file" | cut -d' ' -f1)"
  if [ "$actual" != "$sha" ]; then
    echo "error: SHA-256 of $file of $PREVIOUS is $actual, its manifest has $sha" >&2
    exit 1
  fi
}

build_piece() {
  local name="$1" stage="$2"
  case "$name" in
    base)
      mkdir -p "$stage"
      cp "$PINS" "$stage/pins.json"
      cp "$ROOT/scripts/install.sh" "$stage/install.sh"
      ;;
    brew) "$ROOT/scripts/brew.sh" "$stage" ;;
    freetype | gmp | nettle | libunistring | libtasn1 | gnutls) "$ROOT/scripts/hostlibs.sh" "$name" "$stage" ;;
    llvm) "$ROOT/scripts/llvm.sh" "$stage" ;;
    gstreamer) "$ROOT/scripts/gstreamer.sh" "$stage" ;;
    moltenvk | llvm-mingw | vulkan-loader) "$ROOT/scripts/sdk.sh" "$name" "$stage" ;;
    *)
      echo "error: pieces.json has $name, which build.sh does not know" >&2
      exit 1
      ;;
  esac
}

jq -n --arg version "$version" --arg arch "$ARCH" --arg commit "$commit" \
  '{version: $version, arch: $arch, commit: $commit, pieces: {}}' > "$manifest"
macos="$(sw_vers -productVersion | cut -d. -f1)"
brew_copied=false
brew_installed=false
summary=()
while IFS= read -r name; do
  files_json="$(jq -r --arg name "$name" '.[$name].files[]' "$ROOT/pieces.json" | while read -r file; do
    jq -n --arg file "$file" --arg sha "$(shasum -a 256 "$ROOT/$file" | cut -d' ' -f1)" '{($file): $sha}'
  done | jq -s 'add')"
  inputs="$(jq -S -c -n --arg name "$name" --arg arch "$ARCH" --argjson files "$files_json" \
    --arg macos "$macos" --slurpfile pieces "$ROOT/pieces.json" --slurpfile pins "$PINS" \
    --slurpfile manifest "$manifest" '
    $pieces[0][$name] as $piece
    | {format: 1, piece: $name, arch: $arch,
       pins: (($piece.pins // []) | map({(.): $pins[0][.]}) | add // {}),
       files: $files,
       deps: (($piece.deps // []) | map({(.): $manifest[0].pieces[.].key}) | add // {})}
      + (if $piece.macos then {macos: $macos} else {} end)')"
  key="$(printf '%s' "$inputs" | shasum -a 256 | cut -d' ' -f1)"
  file="$name-$ARCH.tar.xz"
  stage="$stages/$name"

  old="$(jq -c --arg name "$name" --arg key "$key" '.pieces[$name] | select(.key == $key)' "$previous_manifest")"
  if [ -n "$old" ]; then
    copy_previous "$(jq -r .file <<< "$old")" "$(jq -r .sha256 <<< "$old")"
    [ "$(jq -r .file <<< "$old")" = "$file" ] || mv "$DIST/$(jq -r .file <<< "$old")" "$DIST/$file"
    mkdir -p "$stage"
    tar -xJf "$DIST/$file" -C "$stage"
    built_by="$(jq -c .built_by <<< "$old")"
    action=copied
    [ "$name" = brew ] && brew_copied=true
  else
    if [ "$name" != base ] && [ "$name" != brew ] && [ "$brew_copied" = true ] && [ "$brew_installed" = false ]; then
      echo "Installing the Homebrew kegs of the copied brew piece" >&2
      "$OUT/install.sh" >&2 < /dev/null
      brew_installed=true
    fi
    echo "Building $name" >&2
    build_piece "$name" "$stage" < /dev/null
    tar -cf - -C "$stage" . | xz -T0 > "$DIST/$file"
    built_by="$(jq -c -n --arg version "$version" --arg commit "$commit" '{version: $version, commit: $commit}')"
    action=built
  fi
  ditto "$stage" "$OUT"
  for pc in "$OUT"/hostlibs/lib/pkgconfig/*.pc; do
    if [ -f "$pc" ]; then
      sed -i '' "s|^prefix=.*|prefix=$OUT/hostlibs|" "$pc"
    fi
  done

  jq --arg name "$name" --arg file "$file" --arg key "$key" --argjson inputs "$inputs" --argjson built_by "$built_by" \
    --arg sha "$(shasum -a 256 "$DIST/$file" | cut -d' ' -f1)" \
    --arg piece_version "$(jq -r --arg name "$name" '.[$name] | objects | .version // .ref // empty' "$PINS")" \
    '.pieces[$name] = ({file: $file, sha256: $sha, key: $key}
      + (if $piece_version == "" then {} else {version: $piece_version} end)
      + {built_by: $built_by, inputs: $inputs})' "$manifest" > "$manifest.new"
  mv "$manifest.new" "$manifest"
  summary+=("$name $action")
  echo "$name: $action" >&2
done < <(jq -r --arg arch "$ARCH" 'to_entries[] | select((.value.arch // [$arch]) | index($arch)) | .key' "$ROOT/pieces.json")

cp "$manifest" "$DIST/toolchain-$ARCH.json"
cp "$manifest" "$OUT/toolchain.json"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "| Piece ($ARCH) | |"
    echo "|---|---|"
    for line in "${summary[@]}"; do
      echo "| ${line% *} | ${line##* } |"
    done
  } >> "$GITHUB_STEP_SUMMARY"
fi
printf '%s\n' "${summary[@]}"
