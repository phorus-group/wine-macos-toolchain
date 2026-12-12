# wine-macos-toolchain

[![GitHub license](https://img.shields.io/badge/license-Apache%20License%202.0-blue.svg?style=flat)](LICENSE)

Prebuilt compilers and libraries for building Wine and DXMT on macOS, for Intel and Apple silicon.

---

## Table of contents

- [Getting started](#getting-started)
- [Building](#building)
- [Licence](#licence)
- [Authors and acknowledgment](#authors-and-acknowledgment)

---

## Getting started

Download a [release](https://github.com/phorus-group/wine-macos-toolchain/releases) and install it,
with `arm64` in place of `x86_64` on Apple silicon:

```sh
base=https://github.com/phorus-group/wine-macos-toolchain/releases/download/<tag>
curl -fsSLO "$base/toolchain-x86_64.json"
mkdir toolchain
jq -r '.pieces[] | "\(.file) \(.sha256)"' toolchain-x86_64.json | while read -r file sha; do
  curl -fsSLO "$base/$file"
  echo "$sha  $file" | shasum -a 256 -c
  tar -xJf "$file" -C toolchain
done
toolchain/install.sh
```

## Building

```sh
make toolchain
```

The result is in `build/toolchain-<arch>`. Set `ARCH` to `x86_64` or `arm64` to build for another
architecture, and `PREVIOUS` to the manifest of a release to build only what changed since:

```sh
PREVIOUS=https://github.com/phorus-group/wine-macos-toolchain/releases/download/<tag>/toolchain-arm64.json make toolchain
```

## Licence

The scripts are under the [Apache License 2.0](LICENSE). Each component keeps its own licence, listed
in `pins.json`.

## Authors and acknowledgment

Developed and maintained by the [Phorus Group](https://phorus.group) team.
