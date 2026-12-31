#!/bin/bash
# tries of yard_try.gd in four lanes; what they say goes to $OUT/try_<name>.txt
cd "$(dirname "$0")/../.."
for j in "$@"; do echo $j; done | xargs -P4 -I{} bash -c 'J={} timeout 110 $GD --headless --path . -s tests/tools/yard_try.gd 2>&1 | grep -v -E "^Godot|^$|leaked|cleanup|ERROR: (18|[0-9]+) res|ERROR: Pages|   at: " > $OUT/try_{}.txt'
