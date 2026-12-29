// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: the last man =================
   When everybody else of a battle lies in the grass, the last one may think better of it. He throws his sword away and runs. Cut him down, throw the spear, or let him go. */
function nerve() {
  if (!battle || battle.broke || battle.list.length || battle.killed < 5) return; const on = alive(), f = on[0]; if (on.length !== 1 || f.kind && f.kind !== 'archer' || f.arm === 'bow' || f.st !== 'stalk' || !f.came || f.grit > 0 || flat(sub(f.p,P.p)) < 2.6 || cam.film || P.st !== 'ground') return;
  battle.broke = true; f.flees = .001; f.hp = min(f.hp,.5); f.guard = 0; cry('hurt',f,.8); const [h] = [add(f.p,UP,1.1)]; sound('clank',.8); bit(h,[some(1)[0],2.4,some(1)[2]],1.6,.12,[.7,.7,.72],0,1); talk('Ronin: No. No more. Keep your daughter!');
}
function flees(f, dt) {
  if (f.st !== 'stalk') return false; f.flees += dt; const d = sub(f.p,P.p), l = flat(d); if (f.flees < .55) { f.v = mulv(f.v,.9); return true; } const off = atan2(d[0],d[2]); let best = -9, y2 = off; for (const a of [0,.4,-.4,.9,-.9,1.5,-1.5]) { const y = off+a, r = min(roomAt(f.p,y,4),1.2)-abs(a)*.35-abs(wrap(y-f.yaw))*.10; if (r > best) { best = r; y2 = y; } }
  f.yaw += clamp(wrap(y2-f.yaw),-7*dt,7*dt); const trips = f.flees%3.4 > 1.6 && f.flees%3.4 < 2.2, v = trips ? 1.6 : 5+.4*sin(f.flees*1.7), k = 1-exp(-dt*5); f.v = [lerp(f.v[0],sin(f.yaw)*v,k),0,lerp(f.v[2],cos(f.yaw)*v,k)]; f.guard = 0; f.think = 9;
  if (l > 24 && !inView(f) || l > 38 || f.flees > 25) { f.flees = 0; away(f); battle.killed++; goals.gang = 1; sound('win'); talk('He let him run. Somebody has to tell the others.'); } return true;
}
