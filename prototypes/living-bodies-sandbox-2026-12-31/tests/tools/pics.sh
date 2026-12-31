# pics.sh lab dir jobs
mkdir -p $S/$2; rm -f $S/$2/*.png
W="$3" xvfb-run -a -s "-screen 0 640x480x24" timeout 170 $GD --path $S/$1 --windowed --audio-driver Dummy -s ${LOOK:-$S/look.gd} -- $S/$2 2>&1 | grep -E "SCRIPT|SHADER|gd:"
