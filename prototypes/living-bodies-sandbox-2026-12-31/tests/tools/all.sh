#!/bin/bash
# every test of the addon, in four lanes. GD: the Godot program
cd "$(dirname "$0")/../.."
one() { T=${1%:*}; I=${1#*:}; T=$T I=$I N=3 timeout 170 $GD --headless --path . -s tests/tools/all.gd 2>&1 | grep -E "^\| |SCRIPT ERROR|Parse Error" | sort | uniq -c | sed "s@^@$T @"; }
export -f one; for t in tests/unit/*/test_*.gd; do t=${t#tests/unit/}; t=${t%.gd}; echo $t:0; echo $t:1; echo $t:2; done | xargs -P ${LANES:-4} -I{} bash -c 'one {}' > /tmp/all_$$.txt; grep -c " ok " /tmp/all_$$.txt; grep -v " ok " /tmp/all_$$.txt; rm /tmp/all_$$.txt
