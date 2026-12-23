#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

dir=${1:?Pass a directory of downloaded release assets}
tag=${2:?Pass the release tag}
repo=${3:?Pass the producer owner/name}
mode=${4:?Pass native or indexed}
version=${tag#v}
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.]+)?$ ]]
[[ "$mode" == native || "$mode" == indexed ]]
cd "$dir"

# These are flat release assets, never paths. Reject malformed or duplicated
# names before handing the producer-controlled list to sha256sum.
verify_manifest() {
    local manifest=$1
    awk 'NF != 2 || length($1) != 64 || $1 !~ /^[0-9a-f]+$/ ||
         $2 !~ /^[A-Za-z0-9][A-Za-z0-9_.+-]*$/ || seen[$2]++ {exit 1}
         END {if (!NR) exit 1}' "$manifest"
    sha256sum --strict -c "$manifest"
}
verify_manifest checksums.txt
verify_manifest checksums-win.txt

require_asset() {
    local name=$1 manifest=$2
    test -s "$name"
    awk -v name="$name" '$2 == name {found++} END {exit (found == 1 ? 0 : 1)}' "$manifest"
}
for arch in amd64 arm64; do
    require_asset "phonenumber_${version}_linux_${arch}.tar.gz" checksums.txt
    require_asset "phonenumber_${version}_darwin_${arch}.tar.gz" checksums.txt
    require_asset "phonenumber_${version}_windows_${arch}.zip" checksums.txt
done
for arch in armv6 armv7; do
    require_asset "phonenumber_${version}_linux_${arch}.tar.gz" checksums.txt
done
require_asset "phonenumberwin_${version}_windows_amd64.zip" checksums-win.txt

if [[ "$mode" == indexed ]]; then
    index=pull-packager-index.json
    jq -e --arg repo "$repo" --arg tag "$tag" '
        .repository == $repo and .tag == $tag and
        ([.files[].target] | unique) == ["arch", "cask", "ebuild", "flatpak", "nix"] and
        ([.files[].asset] | length) == ([.files[].asset] | unique | length) and
        ([.files[].path] | length) == ([.files[].path] | unique | length) and
        any(.files[]; .target == "cask" and .asset == "phonenumber-cask.rb" and .path == "Casks/phonenumber.rb") and
        all(.files[]; (.sha256 | test("^[a-f0-9]{64}$")) and
                      (.asset | test("^[A-Za-z0-9][A-Za-z0-9_.+-]*$")) and
                      (.asset != "pull-packager-index.json") and
                      (.path | type == "string"))
    ' "$index" >/dev/null
    # In addition to index integrity, check that the cask names the native
    # archive bytes actually present in this draft.
    for platform in linux_amd64 linux_arm64 darwin_amd64 darwin_arm64; do
        asset="phonenumber_${version}_$platform.tar.gz"
        digest=$(awk -v name="$asset" '$2 == name {print $1}' checksums.txt)
        url="https://github.com/$repo/releases/download/$tag/$asset"
        awk -v url="$url" -v digest="$digest" '
            $1 == "url" && $2 == "\"" url "\"" {
                getline
                if ($1 == "sha256" && $2 == "\"" digest "\"") matched++
            }
            END {exit (matched == 1 ? 0 : 1)}
        ' phonenumber-cask.rb
    done
    jq -er '.files[] | "\(.sha256)  \(.asset)"' "$index" | sha256sum --strict -c -
fi
