# wine-macos-toolchain

The tools and libraries that a build of Wine and DXMT for macOS needs beyond Xcode, built once and
published as release files for each architecture.

## What a release has

A release has one file for each piece of the toolchain and architecture, `<piece>-<arch>.tar.xz`,
and one manifest for each architecture, `toolchain-<arch>.json`. The pieces of an architecture
unpack into one folder.

| Piece | Paths in the folder | Architectures |
|---|---|---|
| `base` | `install.sh`, which puts the kegs into the Homebrew prefix, skipping a formula that is already installed, and sets the `prefix` of each pkg-config file of `hostlibs/` to the folder, and `pins.json`, the versions, download URLs and SHA-256 the pieces were built from | both |
| `brew` | `brew/`, the Homebrew kegs of the packages in `pins.json` and of their dependencies, with `formulae.txt` | both |
| `freetype`, `gmp`, `nettle`, `libunistring`, `libtasn1`, `gnutls` | `hostlibs/`, dylibs that name each other by `@loader_path` and are named by `@rpath`, and `licences/<piece>/`, the licence files of the source | both |
| `llvm` | `llvm/`, the LLVM 15 libraries DXMT links | x86_64 |
| `moltenvk` | `moltenvk/`, the MoltenVK headers and `libMoltenVK.dylib` | both |
| `llvm-mingw` | `llvm-mingw/`, the compiler for the Windows half of an arm64 Wine | both |
| `vulkan-loader` | `vulkan-loader/`, the Khronos Vulkan loader | arm64 |

The manifest has the release version, the architecture and the commit, and for each piece its file,
its SHA-256, its version, the release and commit that built it, and its key with the inputs the key
was made from. A consumer pins the manifest by URL and SHA-256, and the manifest pins every piece.

The kegs are built for the Homebrew prefix of the runner, `/usr/local` on x86_64 and
`/opt/homebrew` on arm64.

## Using a release

```sh
base=https://github.com/phorus-group/wine-macos-toolchain/releases/download/<tag>
curl -fsSLO "$base/toolchain-x86_64.json"
shasum -a 256 toolchain-x86_64.json   # compare with SHA256SUMS of the release
mkdir toolchain
jq -r '.pieces[] | "\(.file) \(.sha256)"' toolchain-x86_64.json | while read -r file sha; do
  curl -fsSLO "$base/$file"
  echo "$sha  $file" | shasum -a 256 -c
  tar -xJf "$file" -C toolchain
done
toolchain/install.sh
```

## Building

`make toolchain` builds for the architecture of the shell, or for `ARCH=x86_64` or `ARCH=arm64`. It
puts the unpacked toolchain into `build/toolchain-<arch>`, and the pieces and the manifest into
`build/dist/<arch>`. `RELEASE_VERSION` is `local` when unset. LLVM takes about an hour on a GitHub
runner.

`pieces.json` lists the pieces in build order, with the `pins.json` entries, the files and the other
pieces each one is built from. The key of a piece is the SHA-256 of those inputs and its
architecture, with the keys of the pieces it is built from in place of those pieces. A piece marked
`macos`, the Homebrew kegs, also has the major macOS version of the machine that builds it in its
key, because Homebrew builds for that version and a newer one does not run on an older runner. With
`PREVIOUS` set to the manifest of an earlier release, as a URL or a path, `make toolchain` copies
each piece whose key is the same in that manifest from the folder of that manifest, and builds only
the others.

```sh
PREVIOUS=https://github.com/phorus-group/wine-macos-toolchain/releases/download/<tag>/toolchain-arm64.json make toolchain
```

A new version of FreeType in `pins.json` builds the `freetype` piece and the `base` piece, which has
`pins.json`. A new version of GMP also builds `nettle` and `gnutls`, which are built against it. The
Homebrew packages are built again only when the `brew` list of `pins.json` or `scripts/brew.sh`
changes. Their kegs keep the versions of the runner that built them, given in `brew/formulae.txt`.

## Releases

"Draft Release" in the Actions tab makes a draft with a CalVer tag such as `v2026.12.1-<short sha>`.
Publishing it runs "Release Build", which builds both architectures against the manifests of the
previous published release, uploads the pieces, the manifests and `SHA256SUMS`. Run by hand with a
tag, "Release Build" builds a draft from the commit the draft targets and a published release from
its tag, and skips an architecture whose manifest the release already has.

## Licence

The scripts and workflows are under the [Apache License 2.0](LICENSE). Each component in a release
keeps its own licence, given in `pins.json`.
