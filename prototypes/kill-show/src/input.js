/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- input ----------
const cv = renderer.domElement;
addEventListener('keydown', (e) => { keys[e.code] = true; if (e.code === 'KeyE' && !e.repeat) { tryWheel(); tryLocker(); tryDoor(); } if (e.code === 'KeyF' && !e.repeat) tryGlory(); if ((e.code === 'ShiftLeft' || e.code === 'ShiftRight') && !e.repeat) tryDash(); if ((e.code === 'ControlLeft' || e.code === 'KeyC') && !e.repeat) { e.preventDefault(); trySlide(); } if (state === 'tally' && (e.code === 'Space' || e.code === 'Enter')) endTally(); if (e.code.startsWith('Digit')) { const i = +e.code.slice(5) - 1; if (CFG.weapons[i] && player.ammo[i] > 0) setWeapon(i); } });
addEventListener('keyup', (e) => { keys[e.code] = false; });
addEventListener('mousemove', (e) => { if (state !== 'play' || document.pointerLockElement !== cv) return; player.yaw -= e.movementX * 0.0022 * OPT.sens / 100; player.pitch = Math.max(-1.45, Math.min(1.45, player.pitch - e.movementY * 0.0022 * OPT.sens / 100)); });
addEventListener('mousedown', (e) => { if (state === 'tally') return endTally(); if (e.button === 0 && state === 'play') mouseFire = true; if (e.button === 2) { altHeld = true; fireAlt(); } });
addEventListener('contextmenu', (e) => { if (state === 'play') e.preventDefault(); }); // right click is alt fire
addEventListener('mouseup', (e) => { if (e.button === 0) mouseFire = false; if (e.button === 2) altHeld = false; });
addEventListener('wheel', (e) => { if (state !== 'play') return; const n = CFG.weapons.length; let i = player.w; for (let k = 0; k < n; k++) { i = (i + (e.deltaY > 0 ? 1 : n - 1)) % n; if (player.ammo[i] > 0) break; } setWeapon(i); });
let hadLock = false;
document.addEventListener('pointerlockchange', () => {
  if (document.pointerLockElement === cv) { hadLock = true; return; }
  if (state === 'play' && hadLock) { state = 'pause'; mouseFire = false; altHeld = false; ov.style.display = 'flex'; showPause(); }
});
// Gamepad (standard mapping): left stick move, right stick look, RT fire, LB/RB weapons, A confirm, Start pause
function cycleWeapon(dir) { const n = CFG.weapons.length; let i = player.w; for (let k = 0; k < n; k++) { i = (i + dir + n) % n; if (player.ammo[i] > 0) break; } setWeapon(i); }
function pauseGame() { if (state !== 'play') return; state = 'pause'; ov.style.display = 'flex'; showPause(); document.exitPointerLock && document.exitPointerLock(); }
function confirmUi() { if (state === 'tally') return endTally(); const b = document.activeElement && ov.contains(document.activeElement) ? document.activeElement : ov.querySelector('button'); b && b.click(); }
function pollInput(dt) {
  const gp = navigator.getGamepads ? [...navigator.getGamepads()].find((g) => g && g.connected) : null, dz = (v) => (Math.abs(v) < CFG.input.deadzone ? 0 : v);
  pad.x = pad.y = 0; let padFire = false;
  if (gp) {
    const btn = (i) => !!(gp.buttons[i] && gp.buttons[i].pressed), hit = (i) => btn(i) && !pad.prev[i];
    pad.x = dz(gp.axes[0] || 0); pad.y = dz(gp.axes[1] || 0);
    if (state === 'play') {
      player.yaw -= dz(gp.axes[2] || 0) * CFG.input.padLook * dt; player.pitch = Math.max(-1.45, Math.min(1.45, player.pitch - dz(gp.axes[3] || 0) * CFG.input.padLook * 0.7 * dt));
      padFire = btn(7); pad.jump = btn(3); pad.alt = btn(6); if (hit(6)) fireAlt(); if (hit(1)) tryGlory(); if (hit(0)) tryDash(); if (hit(2)) trySlide(); if (hit(5)) cycleWeapon(1); if (hit(4)) cycleWeapon(-1); if (hit(9)) pauseGame();
    } else if (hit(0) || hit(9)) { initAudio(); confirmUi(); }
    else if (hit(12) || hit(13)) { const bs = [...ov.querySelectorAll('button,select,input')], i = bs.indexOf(document.activeElement); const n = bs[(i + (hit(13) ? 1 : -1) + bs.length) % bs.length]; n && n.focus(); }
    pad.prev = gp.buttons.map((b) => b.pressed);
  }
  firing = state === 'play' && (mouseFire || padFire || tch.fire);
  touchEl.style.visibility = state === 'play' ? '' : 'hidden'; // touch buttons only during play
}
// Touch: left side is a floating move stick, the right side drags to look, plus fire / swap / pause buttons
const touchEl = document.createElement('div'); touchEl.id = 'touch';
touchEl.innerHTML = '<div id="stick"></div><div id="knob"></div><button id="tFire" aria-label="Fire">FIRE</button><button id="tSwap" aria-label="Next weapon">SWAP</button><button id="tDash" aria-label="Dash">DASH</button><button id="tSlide" aria-label="Slide">SLIDE</button><button id="tGlory" aria-label="Glory kill">GLORY</button><button id="tPause" aria-label="Pause">II</button>';
document.body.appendChild(touchEl);
const tIds = { move: null, look: null }, tOrg = { x: 0, y: 0 }, tLast = { x: 0, y: 0 };
const btnHold = (id, on, off) => { const b = $(id); b.addEventListener('touchstart', (e) => { e.preventDefault(); on(); }, { passive: false }); b.addEventListener('touchend', (e) => { e.preventDefault(); off && off(); }, { passive: false }); };
btnHold('tFire', () => { tch.fire = true; }, () => { tch.fire = false; });
btnHold('tSwap', () => cycleWeapon(1)); btnHold('tPause', pauseGame); btnHold('tDash', tryDash); btnHold('tSlide', trySlide); btnHold('tGlory', tryGlory); // dash and slide go the way the stick points
addEventListener('touchstart', (e) => {
  touchEl.classList.add('on'); if (state !== 'play' || e.target.closest('#touch button')) return; e.preventDefault();
  for (const t of e.changedTouches) {
    if (t.clientX < innerWidth * 0.45 && tIds.move === null) { tIds.move = t.identifier; tOrg.x = t.clientX; tOrg.y = t.clientY; for (const id of ['stick', 'knob']) { const el = $(id); el.style.display = 'block'; el.style.left = t.clientX + 'px'; el.style.top = t.clientY + 'px'; } }
    else if (tIds.look === null) { tIds.look = t.identifier; tLast.x = t.clientX; tLast.y = t.clientY; }
  }
}, { passive: false });
addEventListener('touchmove', (e) => {
  if (state !== 'play') return; e.preventDefault();
  for (const t of e.changedTouches) {
    if (t.identifier === tIds.move) { const R = 60, dx = t.clientX - tOrg.x, dy = t.clientY - tOrg.y, d = Math.min(R, Math.hypot(dx, dy)) / (Math.hypot(dx, dy) || 1);
      tch.x = dx * d / R; tch.y = dy * d / R; const k = $('knob'); k.style.left = tOrg.x + dx * d + 'px'; k.style.top = tOrg.y + dy * d + 'px'; }
    else if (t.identifier === tIds.look) { player.yaw -= (t.clientX - tLast.x) * CFG.input.touchLook; player.pitch = Math.max(-1.45, Math.min(1.45, player.pitch - (t.clientY - tLast.y) * CFG.input.touchLook)); tLast.x = t.clientX; tLast.y = t.clientY; }
  }
}, { passive: false });
const tEnd = (e) => { for (const t of e.changedTouches) { if (t.identifier === tIds.move) { tIds.move = null; tch.x = tch.y = 0; $('stick').style.display = $('knob').style.display = 'none'; } if (t.identifier === tIds.look) tIds.look = null; } };
addEventListener('touchend', tEnd); addEventListener('touchcancel', tEnd);
// going live from the title opens the show on the sweep round set 1
function go() { initAudio(); ov.style.display = 'none'; if (state === 'menu') { RUNSTAT.t0 = gt; applyCheats(); entranceStart(); } state = 'play'; try { const r = cv.requestPointerLock(); r && r.catch && r.catch(() => {}); } catch (e) {} }
// ---------- menus & options ----------
const TITLE_HTML = ov.innerHTML;
function showTitle() { ov.innerHTML = TITLE_HTML; bindMenu(); renderTitleScores(); }
function showPause() { ov.innerHTML = '<h1>PAUSED</h1><p>We\'ll be right back after these messages.</p><div><button id="go">RESUME</button><button id="optb" class="sec">OPTIONS</button><button id="mm" class="sec">MAIN MENU</button></div>'; bindMenu();
  if (typeof TEST !== 'undefined' && TEST) { const b = document.createElement('button'); b.className = 'sec'; b.textContent = 'BACK TO EDITOR'; b.onclick = () => { location.href = 'editor.html?set=' + encodeURIComponent(TEST.name); }; $('mm').after(b); } // a test run from the set editor goes straight back
  $('mm').onclick = () => { if ($('mm').dataset.sure) location.href = location.pathname; else { $('mm').dataset.sure = 1; $('mm').textContent = 'QUIT THIS RUN?'; } }; } // a second click confirms; reloading starts clean on the title
function bindMenu() { $('go').onclick = go; $('optb').onclick = showOptions; if ($('edb')) $('edb').onclick = () => { location.href = 'editor.html'; }; $('go').focus(); }
const sel = (name, label, opts) => `<label for="o-${name}">${label}</label><select id="o-${name}" name="${name}">${opts.map(([v, t]) => `<option value="${v}"${OPT[name] === v ? ' selected' : ''}>${t}</option>`).join('')}</select>`;
const rng = (k, label, min, max, step, u) => `<label for="o-${k}">${label}</label><span class="rng"><input id="o-${k}" type="range" name="${k}" min="${min}" max="${max}" step="${step}" value="${OPT[k]}" data-u="${u}" aria-valuetext="${OPT[k]}${u}"><output>${OPT[k]}${u}</output></span>`;
function showOptions() {
  const back = state === 'pause' ? showPause : showTitle;
  const before = JSON.stringify(OPT); // Back undoes this visit's changes; Confirm keeps them
  ov.innerHTML = `<h1>OPTIONS</h1><form class="opts scroll" id="opts">
    ${sel('difficulty', 'Difficulty', [['easy', 'Easy'], ['normal', 'Normal'], ['hard', 'Hard'], ['nightmare', 'Nightmare']])}
    ${rng('volume', 'Master volume', 0, 100, 5, '%')}${rng('musicVol', 'Music', 0, 100, 5, '%')}${rng('sfxVol', 'Sound effects', 0, 100, 5, '%')}${rng('voiceVol', 'Announcer', 0, 100, 5, '%')}
    ${rng('fov', 'Field of view', 60, 110, 1, '°')}${rng('sens', 'Mouse sensitivity', 25, 300, 5, '%')}
    ${sel('gore', 'Gore', [['off', 'Off'], ['low', 'Low'], ['normal', 'Normal'], ['extreme', 'Extreme']])}
    ${sel('pixel', 'Pixel size', [['chunky', 'Chunky'], ['medium', 'Medium'], ['sharp', 'Sharp']])}
    <label for="o-crt">TV scanlines</label><input id="o-crt" type="checkbox" name="crt"${OPT.crt ? ' checked' : ''}>
    <label for="o-shake">Screen shake</label><input id="o-shake" type="checkbox" name="shake"${OPT.shake ? ' checked' : ''}>
    <label for="o-god">Cheat: god mode</label><input id="o-god" type="checkbox" name="godMode"${OPT.godMode ? ' checked' : ''}>
    <label for="o-inf">Cheat: unlimited ammo</label><input id="o-inf" type="checkbox" name="infAmmo"${OPT.infAmmo ? ' checked' : ''}>
    <label for="o-all">Cheat: all weapons</label><input id="o-all" type="checkbox" name="allGuns"${OPT.allGuns ? ' checked' : ''}>
  </form><div class="optbar"><button id="confirm">CONFIRM</button><button id="back" class="sec">BACK</button></div>`;
  const f = $('opts');
  f.oninput = (ev) => {
    const t = ev.target; OPT[t.name] = t.type === 'checkbox' ? t.checked : t.type === 'range' ? +t.value : t.value;
    if (t.type === 'range') { t.setAttribute('aria-valuetext', t.value + t.dataset.u); t.nextElementSibling.textContent = t.value + t.dataset.u; initAudio(); sfx.pick(); }
    applyOpts();
  };
  $('confirm').onclick = back; $('back').onclick = () => { Object.assign(OPT, JSON.parse(before)); applyOpts(); back(); }; $('o-difficulty').focus();
}
function applyOpts() {
  try { localStorage.setItem('killshow-options', JSON.stringify(OPT)); } catch (e) {}
  resize(); setVolumes(); applyCheats();
}
const cheatGuns = new Set(); // guns the cheat handed out that you had not found yourself
function applyCheats() { // all weapons: every gun (not the Rampage chainsaw) in hand with a full load; unlimited ammo keeps it there. Off again: those guns go back
  if (!OPT.allGuns) { if (!cheatGuns.size) return; for (const i of cheatGuns) { owned.delete(i); player.ammo[i] = 0; } cheatGuns.clear(); if (player.ammo[player.w] <= 0) setWeapon(1); updateHud(); return; }
  CFG.weapons.forEach((w, i) => { if (i === 0 || w.ammo === Infinity) return; if (!(player.ammo[i] > 0)) cheatGuns.add(i); owned.add(i); player.ammo[i] = Math.max(player.ammo[i], w.give || w.pickN || 20); }); updateHud();
}
bindMenu();
