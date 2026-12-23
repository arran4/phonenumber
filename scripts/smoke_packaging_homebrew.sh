#!/usr/bin/env bash
set -euo pipefail

recipe=${1:?Pass the generated cask filename}
expected=${2:?Pass the runner archive suffix}
case "$(uname -s)/$(uname -m)" in
    Linux/x86_64) native=linux_amd64; cpu=x86-64 ;;
    Linux/aarch64) native=linux_arm64; cpu=aarch64 ;;
    Darwin/x86_64) native=darwin_amd64; cpu=x86_64 ;;
    Darwin/arm64) native=darwin_arm64; cpu=arm64 ;;
    *) echo "Unsupported runner: $(uname -s)/$(uname -m)" >&2; exit 1 ;;
esac
test "$native" = "$expected"

if ! command -v brew >/dev/null && [[ -x /home/linuxbrew/.linuxbrew/bin/brew ]]; then
    PATH="/home/linuxbrew/.linuxbrew/bin:$PATH"
    export PATH
fi
command -v brew
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1

# Treat the downloaded recipe as data before installing it. By checking all
# four selections against the upstream checksums, one runnable route cannot
# hide a bad or missing archive for a different runner.
tmp=$(mktemp -d)
tap=phonenumber-ci/smoke
cask="$tap/phonenumber"
tapped=false
trusted=false
install_attempted=false
cleanup() {
    if "$install_attempted"; then brew uninstall --cask "$cask" >/dev/null 2>&1 || true; fi
    if "$trusted"; then brew untrust --cask "$cask" >/dev/null 2>&1 || true; fi
    if "$tapped"; then brew untap "$tap" >/dev/null 2>&1 || true; fi
    rm -rf "$tmp"
}
trap cleanup EXIT
version=$(sed -n 's/^  version "\([0-9][0-9.]*\)"$/\1/p' "$recipe")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
base="https://github.com/arran4/phonenumber/releases/download/v$version"
curl -fsSL --retry 2 "$base/checksums.txt" -o "$tmp/checksums.txt"
for platform in linux_amd64 linux_arm64 darwin_amd64 darwin_arm64; do
    asset="phonenumber_${version}_$platform.tar.gz"
    digest=$(awk -v name="$asset" '$2 == name {print $1}' "$tmp/checksums.txt")
    [[ "$digest" =~ ^[0-9a-f]{64}$ ]]
    awk -v url="$base/$asset" -v digest="$digest" '
        $1 == "url" && $2 == "\"" url "\"" {
            getline
            if ($1 == "sha256" && $2 == "\"" digest "\"") matched++
        }
        END {exit (matched == 1 ? 0 : 1)}
    ' "$recipe"
    if [[ "$native" == "$platform" ]]; then
        native_digest="$digest"
        native_asset="$asset"
    fi
done

# Use a local throwaway tap, never the production tap or a publisher token.
# Check first so the cleanup cannot remove anything already installed.
if brew tap | grep -Fx "$tap" >/dev/null || brew list --cask --versions | grep -E "^phonenumber([[:space:]]|$)" >/dev/null; then
    echo "Smoke-test tap or cask already exists; refusing to modify it" >&2
    exit 1
fi
mkdir -p "$tmp/homebrew-smoke/Casks"
cp "$recipe" "$tmp/homebrew-smoke/Casks/phonenumber.rb"
git -C "$tmp/homebrew-smoke" init -q
git -C "$tmp/homebrew-smoke" add Casks/phonenumber.rb
git -C "$tmp/homebrew-smoke" -c user.name='PhoneNumber Smoke' -c user.email='smoke@example.invalid' commit -qm 'Stage exact candidate cask'
brew tap "$tap" "file://$tmp/homebrew-smoke"
tapped=true
# Homebrew 7 requires explicit trust for third-party casks. Trust only this
# generated cask, in the disposable runner; never disable the trust check.
brew trust --cask "$cask"
trusted=true

brew fetch --cask "$cask"
archive=$(brew --cache --cask "$cask")
test -s "$archive"
printf '%s  %s\n' "$native_digest" "$archive" | shasum -a 256 -c -
install_attempted=true
brew install --cask "$cask"

binary="$(brew --prefix)/bin/drawphonecli"
test -x "$binary"
kind=$(file -Lb "$binary")
printf '%s: %s\n' "$native_asset" "$kind"
[[ "$kind" == *"$cpu"* ]]
tar -xOf "$archive" drawphonecli > "$tmp/upstream-cli"
cmp "$tmp/upstream-cli" "$binary"

output=$("$binary" -text abc -outfile "$tmp/fixture.png")
printf '%s\n' "$output" | grep -Fx "'2.22.222'"
python3 - "$tmp/fixture.png" <<'PY'
import struct
import sys
from pathlib import Path

png = Path(sys.argv[1]).read_bytes()
assert png.startswith(b"\x89PNG\r\n\x1a\n") and png[12:16] == b"IHDR"
assert min(struct.unpack(">II", png[16:24])) > 0
PY
