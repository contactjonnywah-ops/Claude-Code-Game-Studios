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
/* A fence or a rock between him and the hero: he goes round it. A flood runs out from the hero over the squares of two studs round about, twice a second, and a man goes downhill in it */
const FLOOD = 56, flood = { x:0, z:0, t:-9, d:new Int16Array(FLOOD*FLOOD), q:new Int16Array(FLOOD*FLOOD) }, cellAt3 = p => { const [x,z] = flatTo(p[0],p[2]); return [Math.floor(x/2)-flood.x,Math.floor(z/2)-flood.z]; }, midOf = (i,j) => toFlat((flood.x+i)*2+1,(flood.z+j)*2+1);
function floods() {
  const N = FLOOD, { d, q } = flood, [x,z] = flatTo(P.p[0],P.p[2]); flood.x = Math.floor(x/2)-N/2; flood.z = Math.floor(z/2)-N/2; flood.t = clock; d.fill(-1); let a = 0, b = 0; const c = N/2*N+N/2; d[c] = 0; q[b++] = c;
  while (a < b) { const k = q[a++], i = k%N, j = k/N|0; for (const [u,v] of [[1,0],[-1,0],[0,1],[0,-1]]) { const m = i+u, n = j+v, e = n*N+m; if (m < 0 || n < 0 || m >= N || n >= N || d[e] !== -1) continue; const p = midOf(m,n); if (wallAt(p[0],p[2]) < (d[k] < 3 ? .15 : .40) || kindAt(p[0],p[2]) >= WET) { d[e] = -2; continue; } d[e] = d[k]+1; q[b++] = e; } }
}
function detours(f, dt) {
  if (f.st !== 'stalk' || f.fear > 0) return false;
  if ((f.look9 = (f.look9 || 0)-dt) <= 0) { f.look9 = .15+rng()*.05; const d = sub(P.p,f.p), l = flat(d), n = min(9,Math.ceil(l/.6)); let shut = false; for (let k = 1; k < n && !shut; k++) { const q = add(f.p,d,k/n); shut = wallAt(q[0],q[2]) < .06; } f.way9 = null; if (!shut || l < 1.2) return false; if (clock-flood.t > .5 || clock < flood.t) floods();
    const [i,j] = cellAt3(f.p), at9 = (m,n) => m < 0 || n < 0 || m >= FLOOD || n >= FLOOD ? -1 : flood.d[n*FLOOD+m]; let best = at9(i,j) < 0 ? 1e9 : at9(i,j), to = null; for (let r = 1; r < 5 && !to; r++) for (let u = -r; u <= r; u++) for (let v = -r; v <= r; v++) { const e = at9(i+u,j+v); if (r === 1 && u && v && (at9(i+u,j) < 0 || at9(i,j+v) < 0)) continue; /* not through a corner */ if (e >= 0 && e < best) { best = e; to = midOf(i+u,j+v); } if (best < 1e9 && r > 1) break; }
    if (!to) { if ((f.lost9 = (f.lost9 || 0)+1) > 12 && l > 4 && !inView(f)) { const p = battle && doorFor(); if (p) { f.p = p; f.v = [0,0,0]; f.b = null; } f.lost9 = 0; } return false; } f.lost9 = 0; f.way9 = atan2(to[0]-f.p[0],to[2]-f.p[2]); if (f.was9 && len(sub(f.p,f.was9)) < .5) { if (++f.wedge9 > (inView(f) ? 24 : 10)) { f.p = [to[0],0,to[2]]; f.b = null; f.wedge9 = 0; } } /* stuck fast between two rocks */ else { f.was9 = [...f.p]; f.wedge9 = 0; } }
  if (f.way9 == null) return false; const k = 1-exp(-dt*7), v = 3.6; f.v = [lerp(f.v[0],sin(f.way9)*v,k),0,lerp(f.v[2],cos(f.way9)*v,k)]; f.yaw += clamp(wrap(f.way9-f.yaw),-6*dt,6*dt); f.think = max(f.think,.3); return true;
}
