# wine-macos-toolchain

The tools and libraries that a build of Wine and DXMT for macOS needs beyond Xcode, built once and
published as one release file for each architecture.

## What a release file has

| Path | What it is | Architectures |
|---|---|---|
| `brew/` | The Homebrew kegs of the packages in `pins.json` and of their dependencies, with `formulae.txt` | both |
| `hostlibs/` | FreeType, GnuTLS, Nettle, GMP, libunistring and libtasn1 as dylibs that name each other by `@loader_path` and are named by `@rpath` | both |
| `licences/` | The licence files of those six libraries, from their sources | both |
| `llvm/` | The LLVM 15 libraries DXMT links | x86_64 |
| `moltenvk/` | The MoltenVK headers and `libMoltenVK.dylib` | both |
| `llvm-mingw/` | llvm-mingw, the compiler for the Windows half of an arm64 Wine | both |
| `vulkan-loader/` | The Khronos Vulkan loader | arm64 |
| `pins.json` | The versions, download URLs and SHA-256 the file was built from | both |
| `toolchain.json` | The release version, the architecture, the commit and the kegs | both |
| `install.sh` | Puts the kegs into the Homebrew prefix, skipping a formula that is already installed, and sets the `prefix` of each pkg-config file of `hostlibs/` to the unpacked folder | both |

The kegs are built for the Homebrew prefix of the runner, `/usr/local` on x86_64 and
`/opt/homebrew` on arm64.

## Using a release

```sh
curl -fsSLO https://github.com/phorus-group/wine-macos-toolchain/releases/download/<tag>/wine-macos-toolchain-<tag>-x86_64.tar.xz
shasum -a 256 wine-macos-toolchain-<tag>-x86_64.tar.xz   # compare with SHA256SUMS of the release
mkdir toolchain && tar -xJf wine-macos-toolchain-<tag>-x86_64.tar.xz -C toolchain
toolchain/install.sh
```

## Building

`make toolchain` builds for the architecture of the shell, or for `ARCH=x86_64` or `ARCH=arm64`, and
writes `build/dist/wine-macos-toolchain-<RELEASE_VERSION>-<arch>.tar.xz`. `RELEASE_VERSION` is
`local` when unset. LLVM takes about an hour on a GitHub runner.

## Releases

"Draft Release" in the Actions tab makes a draft with a CalVer tag such as `v2026.12.1-<short sha>`.
Publishing it runs "Release Build", which builds both architectures and uploads the two files and
`SHA256SUMS`. Run by hand with a tag, and with a branch in `ref` for a draft whose tag does not exist
yet, "Release Build" builds only the files the release does not have.

## Licence

The scripts and workflows are under the [Apache License 2.0](LICENSE). Each component in a release
file keeps its own licence, given in `pins.json`.
