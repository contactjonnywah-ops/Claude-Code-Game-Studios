#!/usr/bin/env bash
# PROTOTYPE - NOT FOR PRODUCTION
# Builds the Windows installer for prototypes/kill-show: tools/desktop/out/KILL-SHOW-LIVE-Setup-<version>.exe
# Usage: cd tools/desktop && npm install && bash build.sh
# electron-builder packages the app (out/win-unpacked); NSIS's own makensis then builds the installer, so no Wine is needed.
set -euo pipefail
cd "$(dirname "$0")"
rm -rf game out/win-unpacked && mkdir -p game
cp -r ../../prototypes/kill-show/{index.html,src,assets,vendor} game/
npx electron-builder --win dir --x64
NSIS=$(ls -d ~/.cache/electron-builder/nsis/nsis-3.*/ | head -1)
VER=$(node -p "require('./package.json').version")
NSISDIR="$NSIS" "$NSIS/linux/makensis" -V2 -DVERSION="$VER" installer.nsi
ls -lh out/*.exe
