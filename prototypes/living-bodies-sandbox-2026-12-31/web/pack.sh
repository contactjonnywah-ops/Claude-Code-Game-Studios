#!/bin/bash
# the Web export as a page for claude.ai: pack.sh new-folder (after: godot --headless --export-release Web build/web/index.html)
set -e; H=$(cd "$(dirname "$0")" && pwd); W=$H/../build/web; mkdir -p "$1"; cd "$1"
split -b 20000000 -d --additional-suffix=.bin "$W/index.wasm" engine; cp "$W/index.js" engine.js; cp "$W/index.pck" game.bin; cp "$W"/index.audio.*.js .
sed "s/GAME_SIZE/$(stat -c %s game.bin)/; s/ENGINE_SIZE/$(stat -c %s "$W/index.wasm")/" "$H/index.html" > index.html
