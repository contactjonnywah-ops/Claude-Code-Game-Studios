// PROTOTYPE - NOT FOR PRODUCTION
function score(dt) {
  const q = Math.floor(beat.now*4), on = q !== drum.n; drum.n = q; if (!on || beat.peak > beat.now) return; /* crescendo() has the drums */
  if (beat.song || !tune.drums || P.hp <= 0 || duel?.ready || !duel && cam.fight < .5) return; const k = SCORE[duel ? 0 : min(3,beat.heat*3.4+(E.rage && E.hp > 0 ? 1 : 0)|0)][(q%16+16)%16]; if (k !== '.') sound(k === 'D' ? 'don' : 'ka',tune.drums*(q%16 ? .55 : .85)*(duel ? .6 : 1));
}
