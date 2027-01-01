#!/bin/bash
# PROTOTYPE - NOT FOR PRODUCTION
# Random orders, several runs side by side (see soak_try.gd): SEEDS="1 2 3 4" MINUTES=2 [HURT=1] [MIX=1] [CALM=1] bash tests/tools/soak.sh
# Needs $GD from setup.sh. Prints the totals, then who fell or got stuck, then the jerks.
cd "$(dirname "$0")/../.." || exit 1; : "${GD:?first: source tests/tools/setup.sh}"; export MINUTES=${MINUTES:-2}; o=$(mktemp -d)
for s in ${SEEDS:-1 2 3 4}; do (SEED=$s timeout 117 "$GD" --headless --path . -s tests/tools/soak_try.gd 2>&1 | grep "^SOAK\|^FELL\|^STUCK\|^JERK\|^LOST\|SCRIPT" | sed "s/^/$s /" > "$o/$s") & done; wait
for w in SOAK "FELL\|STUCK\|LOST\|SCRIPT" JERK; do cat "$o"/* | grep "$w" | cut -c1-210; done
