#!/bin/bash
# Installs the Homebrew packages of pins.json, and the Python formulae they need first, so that a
# Python the runner image put in place without Homebrew's links does not stop the install. Then packs
# the kegs of those packages and of their dependencies into <stage>/brew, with formulae.txt.
#   brew.sh <stage>
source "$(dirname "$0")/lib.sh"

stage="$1"
packages=()
while IFS= read -r package; do packages+=("$package"); done < <(jq -r '.brew[]' "$PINS")
pythons=()
while IFS= read -r formula; do pythons+=("$formula"); done < <(brew deps --union --formula "${packages[@]}" | grep '^python@' || true)
if [ "${#pythons[@]}" -gt 0 ]; then
  brew install --overwrite "${pythons[@]}"
fi
brew install "${packages[@]}"

cellar="$(brew --cellar)"
prefix="$(brew --prefix)"
mkdir -p "$stage/brew"
formulae=("${packages[@]}")
while IFS= read -r formula; do formulae+=("$formula"); done < <(brew deps --union --formula "${packages[@]}")
brew info --json=v2 --formula "${formulae[@]}" | jq -r '.formulae[] | "\(.name) \(.keg_only)"' | LC_ALL=C sort -u \
  | while read -r formula keg_only; do
    keg="$(basename "$(cd -P "$prefix/opt/$formula" && pwd)")"
    tar -cf - -C "$cellar/$formula" "$keg" | xz -T0 > "$stage/brew/$formula-$keg.tar.xz"
    echo "$formula $keg $keg_only" >> "$stage/brew/formulae.txt"
  done
