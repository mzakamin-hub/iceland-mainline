# CI builds of Arch Linux ARM packages (branch `ci/arch-packages`)

Build recipes for **test packages** of the OnePlus Pad 4 port. The workflow
[`arch-packages.yml`](../.github/workflows/arch-packages.yml) builds them natively on GitHub's arm64 runner, which is much
faster than an emulated build on a PC. The normal recipes of the project are in [`packaging/arch`](../packaging/arch).

**The packages made here are unsigned and not a release.** They are kept as workflow artifacts for 7 days. The packages the
tablet installs are checked and signed on the maintainer's PC; the signing key is not on GitHub, and the workflow uses no
secrets.

| Directory | Package |
|---|---|
| `arch/mesa-iceland/` | Mesa (main, 471d3d2) with the Adreno 840 patches, without libdisplay-info: `mesa-iceland`, `vulkan-freedreno-iceland`, `vulkan-swrast-iceland`, `vulkan-virtio-iceland`, `opencl-mesa-iceland` |
| `arch/kwin-effect-rounded-corners/` | [KDE-Rounded-Corners](https://github.com/matinlotfali/KDE-Rounded-Corners) at a pinned commit |
| `arch/kwin-effects-better-blur-dx/` | [Better Blur DX](https://github.com/xarblu/kwin-effects-better-blur-dx) 2.6.0 |
| `arch/libcamera-iceland-af/` | libcamera 0.7.2 with the autofocus patches of the project and two fixes that change no picture (0.7.2-6) |
| `arch/libcamera-iceland-full/` | the same plus patches that change exposure and dark areas (0.7.2-6.1); install one of the two, the package names are equal |

## How a build runs

A push to this branch starts one job per directory `ci/arch/<package>/` that has a `PKGBUILD`. Each job

1. downloads the official Arch Linux ARM root file system and checks its signature against the fingerprint of the Arch Linux
   ARM build key,
2. updates it in a container (`pacman -Syu`, official mirrors) and installs the build dependencies of the PKGBUILD,
3. runs `makepkg` as a normal user,
4. checks the packages (name, version, packager, linked libraries, no paths with a user name) and uploads them with the
   PKGBUILD and `SHA256SUMS`.

The packages are built against the Arch Linux ARM versions of that day. The log step "Versions to compare with the tablet"
shows them; a KWin effect works only with the KWin version it was built for, and Mesa needs the same LLVM version.

## Adding a package

Put its directory with the PKGBUILD, patches and notice files below `ci/arch/`. Sources that are not in the directory need a
public URL and a checksum in the PKGBUILD. A source that is a `git archive` (as Mesa's tarball) needs `_giturl`, `_commit` and
`_tree` in the PKGBUILD and must be the first source, named `<prefix>.tar.xz`; the workflow makes it after it has checked the
tree id. The version must have no epoch (GitHub refuses artifact files with a colon in the name).

Patches keep their authors, origin and licence notes in their headers; `arch/mesa-iceland/NOTICE-armada-patches.txt` has the
notice for the two patches from Armada.
