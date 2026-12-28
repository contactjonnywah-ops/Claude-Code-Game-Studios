// PROTOTYPE - NOT FOR PRODUCTION
function score(dt) {
  const q = Math.floor(beat.now*4), on = q !== drum.n; drum.n = q; if (drum.hush > 0) { drum.hush -= dt; drum.owed = true; return; } if (!on) return; if (drum.owed) { if (q%4) return; drum.owed = false; return sound('don',1.5*tune.drums); } /* on the next beat, not somewhere between two */
  if (beat.song || !tune.drums || P.hp <= 0 || !duel && cam.fight < .5) return; const k = SCORE[duel ? 0 : min(3,beat.heat*3.4+(E.rage && E.hp > 0 ? 1 : 0)|0)][(q%16+16)%16]; if (k !== '.') sound(k === 'D' ? 'don' : 'ka',tune.drums*(q%16 ? .55 : .85)*(duel ? .6 : 1));
}
