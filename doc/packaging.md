# Packaging and release handover

GoReleaser remains responsible for application binaries. Pull Packager generates package definitions from those release archives; it does not rebuild the application.

| Candidate | Command | Verified upstream archive selection |
| --- | --- | --- |
| Homebrew cask | `drawphonecli` | macOS and Linux, amd64 and arm64 (same as the legacy cask) |
| Arch and Nix | `drawphonecli` | Linux amd64 and arm64 |
| Gentoo binary ebuild | `drawphonecli` | Linux amd64 and arm64; ARM32 deliberately omitted |
| Flatpak | `drawphonegui` | Linux amd64 only; GTK 3 from the GNOME runtime |

The v1.0.16 Linux amd64 archive contains both commands. The Linux arm64, armv6 and armv7 archives are CLI-only; they must not be advertised as GUI installs. The archive compiler metadata confirms `GOARCH=arm GOARM=6` and `GOARCH=arm GOARM=7` for the separate 32-bit builds, and `GOARCH=arm64 GOARM64=v8.0` for the 64-bit one. No ARM32 binary has been run for this migration; the Gentoo target leaves both out rather than giving an overlay-wide ARM guarantee. The separate Windows GUI build is outside these recipe targets.

The published Linux GUI was launched in GTK 3 under Xvfb. Its default “Hello how are you?” input (font size 12) produced a 552×626 PNG that matched the released CLI output pixel for pixel. The Flatpak launcher uses the same amd64 executable. Native Flatpak build and install are separate checks: the pull request check runs them on a disposable runner. For later manual rechecks, select `native_flatpak` in **Pull Packager candidate verification**. Flatpak exposes the Pictures directory for saving PNGs and does not receive network or access to the whole home directory.

The pull request workflow stages recipes and an index as a CI artifact. It cannot upload release assets, alter the tap, or start receivers. The Homebrew smoke matrix installs the generated cask from a disposable local tap on Linux and macOS, amd64 and arm64. It checks the released archive digest against the installed CLI, then runs a text-to-PNG fixture. It defaults to v1.0.16 for reproducibility; supply a different existing test release through workflow dispatch.

## Before enabling publication

1. Verify candidate generation and native installation on the supported targets. For Flatpak, also launch from the desktop entry and export a fixture PNG into Pictures.
2. In one cutover, stop GoReleaser's legacy Homebrew cask publisher. Keep GoReleaser building native files into a **draft** GitHub release; wait for the Linux and Windows uploads to succeed before running Pull Packager.
3. Run Pull Packager with its upload option against that draft (the package index is uploaded last). Require the index before publishing the draft. Only then allow receivers to process that tagged release. Do not re-enable the legacy tap publisher while the Pull Packager tap receiver handles this app.
4. Confirm the next published release and receiver output reference the same tag and that only one writer updates the Homebrew cask. No need to modify the existing v1.0.16 release for this cutover.
