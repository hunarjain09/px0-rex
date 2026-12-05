#!/bin/sh
# Build px0 from vendor/px0 into bin/px0, using a Bun kept in .tools/.
#
# Nothing is installed system-wide: Bun is downloaded once into .tools/bun,
# checked against the release's SHA-256 sums, and put on PATH for this build
# only. Go 1.24+ and curl must already be installed.
set -eu

BUN_VERSION=1.4.5

root=$(cd "$(dirname "$0")/.." && pwd)
tools="$root/.tools"
px0_src="$root/vendor/px0"

case "$(uname -s)-$(uname -m)" in
  Darwin-arm64)  bun_asset=bun-darwin-aarch64 ;;
  Darwin-x86_64) bun_asset=bun-darwin-x64 ;;
  Linux-aarch64|Linux-arm64) bun_asset=bun-linux-aarch64 ;;
  Linux-x86_64)  bun_asset=bun-linux-x64 ;;
  *) echo "setup: unsupported platform $(uname -s)-$(uname -m)" >&2; exit 1 ;;
esac

bun="$tools/bun/bun"
if [ ! -x "$bun" ] || [ "$("$bun" --version 2>/dev/null)" != "$BUN_VERSION" ]; then
  echo "setup: downloading Bun $BUN_VERSION into .tools/bun"
  base="https://github.com/oven-sh/bun/releases/download/bun-v$BUN_VERSION"
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/$bun_asset.zip" "$base/$bun_asset.zip"
  curl -fsSL -o "$tmp/SHASUMS256.txt" "$base/SHASUMS256.txt"
  (cd "$tmp" && grep " $bun_asset.zip\$" SHASUMS256.txt | shasum -a 256 -c -)
  (cd "$tmp" && unzip -q "$bun_asset.zip")
  rm -rf "$tools/bun"
  mkdir -p "$tools"
  mv "$tmp/$bun_asset" "$tools/bun"
fi
echo "setup: Bun $("$bun" --version)"

echo "setup: bundling px0's web assets"
(cd "$px0_src" && PATH="$tools/bun:$PATH" node scripts/build-web.js)

echo "setup: building px0"
mkdir -p "$root/bin"
(cd "$px0_src" && go build -trimpath -ldflags '-s -w' -o "$root/bin/px0" .)
"$root/bin/px0" -version
echo "setup: done. Load rex/px0.lua from ~/.config/rex/init.lua (see README.md)."
