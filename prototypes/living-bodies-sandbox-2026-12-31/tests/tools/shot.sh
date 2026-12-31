#!/bin/bash
# PROTOTYPE - NOT FOR PRODUCTION
# pictures of the sandbox: SIZE=300x380 bash shot.sh /some/new/folder 'w|code|turn,tilt,far|from|step|count'
# e.g. 'w|t.taps(r, Vector3(-4,0,3), [[.1,{"do":"go","at":Vector3(6,0,3)}]])|.2,.2,3.4|.5|.0667|20'
mkdir "$1" || exit 1; cd "$(dirname "$0")/../.."
W="$2" xvfb-run -a -s "-screen 0 1280x800x24" timeout 110 ${GD:?set GD to the Godot program} --path . --windowed --audio-driver Dummy -s tests/tools/room_shot.gd -- "$1" 2>&1 | grep -E "SCRIPT|SHADER|gd:|FAILED|rror" | head -12
