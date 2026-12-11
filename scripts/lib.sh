#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="${BUILD:-$ROOT/build}"
ARCH="${ARCH:-$(uname -m)}"
PINS="$ROOT/pins.json"
DOWNLOADS="$BUILD/downloads"
OUT="$BUILD/toolchain-$ARCH"
DIST="$BUILD/dist/$ARCH"
export ROOT BUILD ARCH PINS DOWNLOADS OUT DIST

pin() {
  jq -r --arg name "$1" --arg field "$2" '.[$name][$field] // empty' "$PINS"
}

fetch() {
  local url sha file actual
  url="$(pin "$1" url)"
  sha="$(pin "$1" sha256)"
  file="$DOWNLOADS/$(basename "$url")"
  mkdir -p "$DOWNLOADS"
  if [ ! -f "$file" ]; then
    curl -fsSL --retry 3 -o "$file.part" "$url"
    mv "$file.part" "$file"
  fi
  actual="$(shasum -a 256 "$file" | cut -d' ' -f1)"
  if [ "$actual" != "$sha" ]; then
    echo "SHA-256 of $file is $actual, pins.json has $sha" >&2
    exit 1
  fi
  echo "$file"
}

checkout() {
  local name="$1" src="$BUILD/src/$1" commit
  commit="$(pin "$name" commit)"
  if [ ! -d "$src/.git" ]; then
    mkdir -p "$src"
    git -C "$src" init -q
  fi
  git -C "$src" fetch -q --depth 1 "$(pin "$name" url)" "$commit"
  git -C "$src" checkout -q --force "$commit"
  echo "$src"
}
