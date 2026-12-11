#!/bin/bash
# Puts the Homebrew kegs of this toolchain into the Homebrew prefix, skipping a formula that is
# already there, and points the pkg-config files of the host libraries at this folder.
set -euo pipefail

dir="$(cd "$(dirname "$0")" && pwd)"
cellar="$(brew --cellar)"
prefix="$(brew --prefix)"
while read -r formula keg keg_only; do
  [ -e "$prefix/opt/$formula" ] && continue
  mkdir -p "$cellar/$formula" "$prefix/opt"
  tar -xJf "$dir/brew/$formula-$keg.tar.xz" -C "$cellar/$formula"
  if [ "$keg_only" = true ]; then
    ln -sfn "../Cellar/$formula/$keg" "$prefix/opt/$formula"
  else
    brew link --overwrite "$formula" > /dev/null
  fi
done < "$dir/brew/formulae.txt"
for pc in "$dir"/hostlibs/lib/pkgconfig/*.pc; do
  [ -f "$pc" ] || continue
  sed -i '' "s|^prefix=.*|prefix=$dir/hostlibs|" "$pc"
done
