// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: the stand-off =================
   Nobody has to: a man who is met with a drawn sword simply fights. Whoever walks up to him with Strike held gets it. From the gong on there is no music, and the insects stop: a drum strikes three times, evenly, each time a little deeper; the fourth stroke is missing, and it is his: let go there and he cuts. His opponent may twitch in between, off the beat: that is a lie, the drum is not.
   A ring closes on the same moment, for whoever plays without sound. No text says what the drum has to do with it. */
const EARLY = .14, LATE = .17; let hushed = false; const drawnOn = f => f === eye && P.st === 'attack' && P.m === 'draw'; /* no warning of his blow: the hero's is under way */
function standoff(dt) {
  /* from the gong on there is only the wind */ if (hushed !== !!duel) DEMO.hush?.(hushed = !hushed);
  if (!duel) { if (P.hp <= 0 || P.p[1] >= 4) return; const f = GANG.filter(f => f.st === 'wait' && !unaware(f)).sort((a,b) => len(sub(a.p,P.p))-len(sub(b.p,P.p)))[0]; if (!f || len(sub(f.p,P.p)) > (POSTS[f.post].near || 7.5) || GANG.some(q => q.post !== f.post && q.hp > 0 && q.st !== 'wait' && len(sub(q.p,P.p)) < 6)) return;
    for (const q of mates(f)) if (q.st === 'wait') settle(q); if (!f.hide) cry('kiai',f,.7); /* he comes at once. Only if the hero walks up to him with Strike held does he stop, and it is settled in one cut */ if (!(inp.held.attack && clock-inp.held.attack > .17) || arm !== 'sword' || tale && (f.kind || f.hide)) return; duel = { f, t:0, held:0, ready:false, on:false }; f.st = 'face'; f.t = 0; sound('gong'); return; }
  const q = duel, f = q.f, l = len(sub(f.p,P.p)), h = inp.held.attack ? clock-inp.held.attack : 0; q.t += dt; for (const o of mates(f)) if (o !== f) o.think = max(o.think,.8);
  if (P.hp <= 0 || f.hp <= 0 || l > 12 || P.block || P.st === 'dodge' || P.calm < .1 || !q.ready && (q.t > 6 || h === 0)) return endDuel();
  if (h > .17 && l < 6 && !q.ready && P.st === 'ground') { const gap = 2*beat.per, first = (Math.ceil((beat.now+.55/beat.per)/2)*2-beat.now)*beat.per; Object.assign(q,{ ready:true, gap, struck:0, drum:[0,1,2,3].map(i => first+i*gap), lie:rng() < .6 ? first+gap*(rng() < .5 ? 1.5 : 2.55) : 1e9 }); delete inp.hit.attack; sound('tick'); }
  if (!q.ready) return; q.held += dt; P.yaw += wrap(atan2(f.p[0]-P.p[0],f.p[2]-P.p[2])-P.yaw)*(1-exp(-dt*14)); const off = q.held-q.drum[3];
  /* the sound is sent off early by as long as it takes to the ear */ if (q.struck < 3 && q.held > q.drum[q.struck]-beat.lag) { const i = q.struck++; DEMO.cue?.('taiko',0,-3-2*i,.7+.15*i); shake = max(shake,.10+.05*i); buzz(15+10*i); }
  if (q.held > q.lie) { q.lie = 1e9; f.twitch = .30; sound('step',2); }
  if (!q.on && off >= 0) { q.on = true; cutting(f,'dash'); f.warned = true; }
  if (!inp.held.attack) { endDuel(); if (off < -EARLY) return cutting(f,'back'); if (!q.on) cutting(f,'dash'); DEMO.cue?.('taiko',max(0,-off-beat.lag),-9,1.3); eye = f; P.flow = abs(off) < .06 ? FLOW : FLOW-1; strike('draw'); epic = .5; } else if (off > LATE) endDuel();
}
