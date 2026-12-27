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

The Linux and Windows GoReleaser configurations build the native archives and separate checksum manifests for the same tag. CI retains each invocation's original `metadata.json`, `artifacts.json` and checksum manifest as small workflow artifacts. The `release-verification.json` member of `.pull-packaging.txtar` declares both builds, required native assets and stable package targets. Pull Packager verifies exact draft bytes against this evidence before generating stable package definitions; the candidate is retained before upload. The final job attaches recipes and verifies the complete draft, including the exact retained package index, before publication. Pre-releases omit the package definitions. Publication retries never alter an existing public release.

If the final job fails, re-run the failed job in the **original tag workflow** instead of starting a fresh release or rebuilding an indexed draft. The same run retains its original build and package candidate evidence. An indexed draft with missing evidence is not publishable automatically; inspect it and resolve explicitly. No native build evidence is attached to public releases.

Run **Pull Packager candidate verification** in GitHub Actions to check an existing stable release without modifying it. For a legacy release without an index, it generates a local candidate from the checked-out configuration. For an indexed release, it verifies the existing native archives, recipes and index against their checksums instead of regenerating published assets. The production draft gate uses Pull Packager's draft-only verifier; the existing published-release check remains separate.
