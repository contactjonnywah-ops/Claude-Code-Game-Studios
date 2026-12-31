#!/bin/bash
# PROTOTYPE - NOT FOR PRODUCTION
# Godot 4.7.2 for a fresh cloud session: source tests/tools/setup.sh [templates]   "templates": also what a web export needs (1.2 GB download)
G=${GODOT_DIR:-$HOME/godot-4.7.2}; U=https://github.com/godotengine/godot/releases/download/4.7.2-stable; mkdir -p $G
export GD=$G/Godot_v4.7.2-stable_linux.x86_64
[ -x $GD ] || { curl -sSfL -o $G/g.zip $U/Godot_v4.7.2-stable_linux.x86_64.zip && unzip -qo $G/g.zip -d $G && rm -f $G/g.zip; }
X=$HOME/.local/share/godot/export_templates/4.7.2.stable
if [ "$1" = templates ] && [ ! -f $X/web_nothreads_release.zip ]; then
	mkdir -p $X; curl -sSfL -o $G/t.tpz $U/Godot_v4.7.2-stable_export_templates.tpz && unzip -qoj $G/t.tpz templates/version.txt templates/web_nothreads_release.zip templates/windows_release_x86_64.exe -d $X && rm -f $G/t.tpz
fi
(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && timeout 110 $GD --headless --path . --import >/dev/null 2>&1); $GD --version
