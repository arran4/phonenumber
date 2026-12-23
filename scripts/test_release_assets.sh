#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
verify="$here/verify_release_assets.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"

tag=v1.2.3
repo=arran4/phonenumber
for platform in linux_amd64 linux_arm64 linux_armv6 linux_armv7 darwin_amd64 darwin_arm64; do
    printf 'fixture %s\n' "$platform" > "phonenumber_1.2.3_$platform.tar.gz"
done
for platform in windows_amd64 windows_arm64; do
    printf 'fixture %s\n' "$platform" > "phonenumber_1.2.3_$platform.zip"
done
printf 'fixture Windows GUI\n' > phonenumberwin_1.2.3_windows_amd64.zip
sha256sum phonenumber_* > checksums.txt
sha256sum phonenumberwin_* > checksums-win.txt

check() { bash "$verify" "$tmp" "$tag" "$repo" "$1" >/dev/null; }
reject() {
    if check "$1" 2>/dev/null; then
        echo "Verifier accepted $2" >&2
        exit 1
    fi
}
check native
reject indexed 'a missing stable index'

for recipe in arch.yaml phonenumber-cask.rb gentoo.ebuild flatpak.json nix.nix; do
    printf 'fixture %s\n' "$recipe" > "$recipe"
done
for platform in linux_amd64 linux_arm64 darwin_amd64 darwin_arm64; do
    asset="phonenumber_1.2.3_$platform.tar.gz"
    read -r checksum _ < <(sha256sum "$asset")
    printf '    url "https://github.com/%s/releases/download/%s/%s"\n    sha256 "%s"\n' \
        "$repo" "$tag" "$asset" "$checksum"
done > phonenumber-cask.rb

cat > targets <<'TARGETS'
arch arch.yaml packages/phonenumber/PKGBUILD
cask phonenumber-cask.rb Casks/phonenumber.rb
ebuild gentoo.ebuild media-gfx/phonenumber-bin/phonenumber-bin-1.2.3.ebuild
flatpak flatpak.json manifests/io.github.arran4.Phonenumber.json
nix nix.nix packages/phonenumber/default.nix
TARGETS
while read -r target asset path; do
    read -r checksum _ < <(sha256sum "$asset")
    jq -n --arg target "$target" --arg asset "$asset" --arg path "$path" --arg sha256 "$checksum" \
        '{target:$target,asset:$asset,path:$path,sha256:$sha256}'
done < targets | jq -s --arg repository "$repo" --arg tag "$tag" '{repository:$repository,tag:$tag,files:.}' > pull-packager-index.json
check indexed
cp pull-packager-index.json original-index.json

jq '.tag = "v0.0.0"' original-index.json > pull-packager-index.json
reject indexed 'a stale index'
jq '.repository = "other/phonenumber"' original-index.json > pull-packager-index.json
reject indexed 'an index for a different producer'
jq 'del(.files[0])' original-index.json > pull-packager-index.json
reject indexed 'an index missing a configured target'
jq '.files += [.files[1]]' original-index.json > pull-packager-index.json
reject indexed 'a duplicate index entry'
cp original-index.json pull-packager-index.json

cp phonenumber-cask.rb original-cask.rb
printf 'tamper\n' >> phonenumber-cask.rb
reject indexed 'a modified cask'
cp original-cask.rb phonenumber-cask.rb
printf 'changed native bytes\n' >> phonenumber_1.2.3_darwin_arm64.tar.gz
sha256sum phonenumber_*.tar.gz phonenumber_*.zip > checksums.txt
check native
reject indexed 'an internally valid cask referencing an older binary checksum'
mv phonenumberwin_1.2.3_windows_amd64.zip held.zip
reject native 'a missing Windows GUI archive'
mv held.zip phonenumberwin_1.2.3_windows_amd64.zip
printf 'tamper\n' >> phonenumber_1.2.3_darwin_arm64.tar.gz
reject native 'a modified native archive'
echo 'Release fixture checks passed; no tag, upload or publication'
