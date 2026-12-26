# Packaging

Download native builds directly from [GitHub Releases](https://github.com/arran4/phonenumber/releases).

Pull Packager generates package definitions using the released archives:

| Package format | Command | Platforms |
| --- | --- | --- |
| Homebrew cask | `drawphonecli` | macOS and Linux, amd64 and arm64 |
| Arch and Nix | `drawphonecli` | Linux amd64 and arm64 |
| Gentoo binary ebuild | `drawphonecli` | Linux amd64 and arm64 |
| Flatpak | `drawphonegui` | Linux amd64 |

The native build configurations also target Linux ARMv6/ARMv7 and Windows CLI, and a separate Windows AMD64 GUI build. The Flatpak uses GTK 3 and permits saving PNGs in Pictures without network or unrestricted home access.

## Releasing

The Linux and Windows GoReleaser configurations build the native archives and separate checksum manifests for the same tag. CI verifies both sets of assets in a draft, attaches Pull Packager definitions and their index for stable releases, and verifies the complete draft before publishing. Pre-releases omit the stable package definitions. Publication retries leave an existing public release unchanged.

Run **Pull Packager candidate verification** in GitHub Actions to check an existing stable release without modifying it. For a legacy release without an index, it generates a local candidate from the checked-out configuration. For an indexed release, it verifies the existing native archives, recipes and index against their checksums instead of regenerating published assets. The production draft gate validates new release assets before publication.
