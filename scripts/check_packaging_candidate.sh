#!/usr/bin/env bash
set -euo pipefail

candidate=${1:?Pass the generated candidate directory}
app=io.github.arran4.Phonenumber
manifest="$candidate/$app-flatpak-manifest.json"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for recipe in phonenumber-cask.rb phonenumber-PKGBUILD phonenumber.nix; do
    test -s "$candidate/$recipe"
    grep -q 'drawphonecli' "$candidate/$recipe"
    if grep -q 'drawphonegui' "$candidate/$recipe"; then
        echo "Unexpected GUI in CLI recipe: $recipe" >&2
        exit 1
    fi
done
for platform in darwin_amd64 darwin_arm64 linux_amd64 linux_arm64; do
    grep -q "_${platform}.tar.gz" "$candidate/phonenumber-cask.rb"
done
shopt -s nullglob
ebuilds=("$candidate"/phonenumber-bin-*.ebuild)
(("${#ebuilds[@]}" == 1))
grep -q 'drawphonecli' "${ebuilds[0]}"
if grep -Eq 'drawphonegui|linux_armv[0-9]' "${ebuilds[0]}"; then
    echo "Unexpected GUI or ARM32 asset in Gentoo CLI recipe" >&2
    exit 1
fi

jq -e --arg app "$app" '
    .["app-id"] == $app and .command == "drawphonegui" and
    (.modules[0].sources | map(select(.type == "archive")) |
       length == 1 and
       (.[0] | (.url | endswith("_linux_amd64.tar.gz")) and
              (.sha256 | test("^[0-9a-f]{64}$")) and .["only-arches"] == ["x86_64"]))
' "$manifest" >/dev/null
for extension in desktop metainfo.xml svg; do
    resource="$app.$extension"
    jq -er --arg resource "$resource" '
        [.modules[].sources[] | select(.type == "inline" and .["dest-filename"] == $resource)] |
        if length == 1 then .[0].contents else error("Expected one resource") end
    ' "$manifest" > "$tmp/$resource"
done
desktop-file-validate "$tmp/$app.desktop"
appstreamcli validate --no-net "$tmp/$app.metainfo.xml"

jq -e --arg manifest "$(basename "$manifest")" '
    .files | (length >= 5 and any(.[]; .asset == $manifest))
' "$candidate/pull-packager-index.json" >/dev/null

while IFS=$'\t' read -r digest asset; do
    [[ "$digest" =~ ^[a-f0-9]{64}$ && "$asset" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]]
    printf '%s  %s\n' "$digest" "$candidate/$asset" | sha256sum --check --status
done < <(jq -er '.files[] | [.sha256, .asset] | @tsv' "$candidate/pull-packager-index.json")
