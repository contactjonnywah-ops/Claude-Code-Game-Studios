/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- audience vote: before the next door opens, the studio audience votes on the next set ----------
// Four polls: which arena comes next (a neighbouring set that still lets the run visit every set), the enemy
// line-up, the trap, and a bonus feature. Bars climb with live jitter, settle, and the winner dings.
const MODS = {
  boom: { name: 'EXPLODING ENEMIES', col: '#ff8a20' },
  gore: { name: 'EXTRA GORE', col: '#ff2030' },
  lowgrav: { name: 'LOW GRAVITY', col: '#60c0ff' },
  blackout: { name: 'BLACKOUT', col: '#b0b0c0' },
};
const LINEUPS = { grunt: 'GRUNT HORDE', gunner: 'GUNNER SQUAD', crawler: 'CRAWLER SWARM', bloater: 'BLOATER PARTY', riot: 'RIOT LINE' };
let MOD = null; // the bonus feature running in the current set
const VOTE_START = "It's time to vote! Audience, you decide what happens next!", VOTE_END = 'The audience has spoken!';
const gridNbrs = (id) => { const g = CFG.grid, x = id % g, z = (id / g) | 0; return [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([dx, dz]) => [x + dx, z + dz]).filter(([a, b]) => a >= 0 && b >= 0 && a < g && b < g).map(([a, b]) => b * g + a); };
function pathFrom(start, todo) { // a route from start through every set in todo (DFS over the grid), or null
  const path = [start], left = new Set(todo); left.delete(start);
  const go = (id) => { if (!left.size) return true; for (const n of gridNbrs(id)) if (left.has(n)) { left.delete(n); path.push(n); if (go(n)) return true; path.pop(); left.add(n); } return false; };
  return go(start) ? path : null;
}
const pick = (arr, n) => arr.slice().sort(() => Math.random() - 0.5).slice(0, n);
function startVote(r) {
  if (clearedN >= rooms.length) { openNext(r); return; }
  const done = new Set(RUN.slice(0, clearedN)), todo = rooms.map((q) => q.id).filter((id) => !done.has(id));
  const arenas = gridNbrs(r.id).filter((id) => !done.has(id) && pathFrom(id, todo)).slice(0, 3);
  const polls = [
    { title: 'NEXT ARENA', opts: arenas.map((id) => ({ key: id, name: LAY[id].name })) },
    { title: 'ENEMIES', opts: pick(Object.keys(LINEUPS), 3).map((k) => ({ key: k, name: LINEUPS[k] })) },
    { title: 'TRAP', opts: pick(HZ_ORDER, 3).map((k) => ({ key: k, name: HZ[k] })) },
    { title: 'BONUS', opts: pick(Object.keys(MODS), 3).map((k) => ({ key: k, name: MODS[k].name })) },
  ];
  for (const P of polls) { // final shares: a clear-ish winner, the rest split what is left
    const w = P.opts.map(() => 0.4 + Math.random()); const tot = w.reduce((a, b) => a + b, 0); P.share = w.map((v) => v / tot);
    P.win = P.share.indexOf(Math.max(...P.share)); P.opts.forEach((o) => (o.cur = 0));
  }
  const el = $('vote'); el.innerHTML = '<h2>THE AUDIENCE DECIDES!</h2><div class="polls">' + polls.map((P, i) => `<div class="poll" id="poll${i}"><h3>${P.title}</h3><div class="bars">`
    + P.opts.map((o, j) => `<div class="opt"><div class="col"><i id="b${i}_${j}"></i></div><b id="p${i}_${j}">0%</b><span>${o.name}</span></div>`).join('') + '</div></div>').join('') + '</div>';
  el.hidden = false; state = 'vote'; drone.visible = false; firing = false; msgEl.textContent = ''; say(VOTE_START, true); sfx.applause(); crowdHype(1);
  const V = CFG.vote, t0 = performance.now(), dinged = polls.map(() => false);
  const tick = () => {
    const t = (performance.now() - t0) / 1000;
    polls.forEach((P, i) => {
      const t1 = V.rise + i * V.stagger, k = 1 - (1 - Math.min(1, t / t1)) ** 2; // each poll settles a little after the one before
      P.opts.forEach((o, j) => { const target = P.share[j] * Math.min(1, k * 1.05) + (k < 1 ? (Math.random() - 0.5) * 0.08 * (1 - k) : 0); o.cur = target;
        $('b' + i + '_' + j).style.height = Math.max(0, o.cur / Math.max(...P.share) * 92).toFixed(1) + '%'; $('p' + i + '_' + j).textContent = Math.max(0, Math.round(o.cur * 100)) + '%'; });
      if (k >= 1 && !dinged[i]) { dinged[i] = true; sfx.ding(); sfx.ooh(); $('poll' + i).querySelectorAll('.opt')[P.win].classList.add('win'); }
    });
    if (t < V.rise + (polls.length - 1) * V.stagger + V.hold) { setTimeout(tick, 33); return; }
    el.hidden = true; applyVote(r, polls); say(VOTE_END, true); sfx.cheer();
  };
  setTimeout(tick, 400);
}
function applyVote(r, polls) {
  const [A, E, T2, B] = polls.map((P) => P.opts[P.win] && P.opts[P.win].key);
  if (A !== undefined) { const done = RUN.slice(0, clearedN), todo = rooms.map((q) => q.id).filter((id) => !done.includes(id)), path = pathFrom(A, todo); if (path) RUN.splice(clearedN, RUN.length, ...path); } // re-plan the rest of the run
  const nr = rooms[RUN[clearedN]]; nr.voteMix = E; nr.mod = B; if (T2 && nr.hzKind !== T2) swapHazard(nr, T2);
  openNext(r); sfx.door(); state = 'play'; if (document.pointerLockElement !== cv) go();
  setTimeout(() => { if (state === 'play') announce(`${LAY[nr.id].name} · ${LINEUPS[E] || ''} · ${MODS[B] ? MODS[B].name : ''}`); }, 300);
}
function swapHazard(r, kind) { // tear down this set's trap and build the voted one in its place
  for (const o of r.hzObjs || []) scene.remove(o); r.hzObjs = []; r.hzKind = kind;
  const add0 = scene.add; scene.add = function (...o) { r.hzObjs.push(...o); return add0.apply(scene, o); };
  try { r.hazard = HAZ[kind](r); } finally { scene.add = add0; }
}
// ---------- bonus features for the set ----------
let blackoutT = 0, blackoutOn = false;
function modStart(r) { MOD = r.mod || null; blackoutOn = false; blackoutT = 1.5; const tag = $('modtag'); tag.hidden = !MOD; if (MOD) { tag.textContent = MODS[MOD].name; tag.style.color = MODS[MOD].col; } }
function modEnd() { MOD = null; $('modtag').hidden = true; }
const gravity = () => (MOD === 'lowgrav' ? CFG.vote.lowGrav : 22);
function updateMods(dt) { // blackout: the set lights die; now and then they stutter back for a moment
  if (state === 'play') twistDarkT = Math.max(0, twistDarkT - dt);
  const dark = (MOD === 'blackout' || twistDarkT > 0) && state === 'play' && !!active;
  if (dark) { blackoutT -= dt; if (blackoutT <= 0) { blackoutOn = !blackoutOn; blackoutT = blackoutOn ? 0.05 + Math.random() * 0.12 : 1.2 + Math.random() * 2.8; if (blackoutOn) sfx.zap(); } }
  const k = dark ? (blackoutOn ? 0.9 : CFG.vote.dark) : 1;
  AMB.intensity = CFG.light.ambient * k; HEMI.intensity = CFG.light.hemi * k;
  for (const l of ROOM_LIGHTS) l.intensity *= k; for (const l of CONE_LIGHTS) l.intensity *= dark && !blackoutOn ? 0 : 1;
  flashLight.distance = dark ? 22 : 12;
}
