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

## Release and Homebrew handover

The producer keeps Linux GoReleaser and the native Windows GUI build. For an
eligible tag, GoReleaser creates a draft, Windows assets are attached to that
same draft, and CI verifies both checksum manifests. The stable-release job
attaches the Pull Packager recipes and index, downloads the uploaded files to
verify the tag, producer, targets and digests, then publishes the draft.
Pre-releases do not carry stable recipes; snapshot builds and already
published tags are not modified. If an indexed draft is retried, it is
verified in place rather than rebuilding archives already named by recipes. The direct GoReleaser tap writer is removed.

Release verification is exercised without publishing:
`bash scripts/test_release_assets.sh` rejects a missing Windows GUI archive,
missing or stale index, wrong producer, missing target, duplicate entry and
corrupt asset. The candidate workflow stays read-only and ships no release.

After the first coordinated stable release, verify its public index before
registering `arran4/phonenumber` in the Homebrew tap's trusted sources. Check
the staged `Casks/phonenumber.rb` matches the new release and the four tested
routes before accepting the receiver update. Other receiver registrations
are separate changes. The tap may remain one version behind during that
brief handover; don't re-enable the legacy writer. No v1.0.16 backfill.

If a job fails before publication, leave the draft unpublished. Retry after
diagnosis. If the draft contains recipe files from an interrupted upload but
no index, inspect and remove only the incomplete generated assets from that
draft before retrying, leaving native checksums and archives intact. Do not
delete a published release to recover a draft.
