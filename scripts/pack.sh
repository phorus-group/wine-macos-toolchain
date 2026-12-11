#!/bin/bash
# Packs the Homebrew kegs of the packages in pins.json and their dependencies, then the whole of
# $OUT with toolchain.json, pins.json and install.sh, into $DIST.
source "$(dirname "$0")/lib.sh"

version="${RELEASE_VERSION:-local}"
cellar="$(brew --cellar)"
prefix="$(brew --prefix)"
rm -rf "$OUT/brew"
mkdir -p "$OUT/brew" "$DIST"
formulae=()
while IFS= read -r package; do formulae+=("$package"); done < <(jq -r '.brew[]' "$PINS")
while IFS= read -r formula; do formulae+=("$formula"); done < <(brew deps --union --formula "${formulae[@]}")
brew info --json=v2 --formula "${formulae[@]}" | jq -r '.formulae[] | "\(.name) \(.keg_only)"' | LC_ALL=C sort -u \
  | while read -r formula keg_only; do
    keg="$(basename "$(cd -P "$prefix/opt/$formula" && pwd)")"
    tar -cf - -C "$cellar/$formula" "$keg" | xz -T0 > "$OUT/brew/$formula-$keg.tar.xz"
    echo "$formula $keg $keg_only" >> "$OUT/brew/formulae.txt"
  done

cp "$PINS" "$OUT/pins.json"
cp "$ROOT/scripts/install.sh" "$OUT/install.sh"
jq -n --arg version "$version" --arg arch "$ARCH" --arg commit "$(git -C "$ROOT" rev-parse HEAD 2> /dev/null || echo unknown)" \
  --rawfile brew "$OUT/brew/formulae.txt" \
  '{version: $version, arch: $arch, commit: $commit, brew: ($brew | split("\n") | map(select(. != "")))}' \
  > "$OUT/toolchain.json"
file="$DIST/wine-macos-toolchain-$version-$ARCH.tar.xz"
rm -f "$file"
tar -cf - -C "$OUT" . | xz -T0 > "$file"
echo "$file"
