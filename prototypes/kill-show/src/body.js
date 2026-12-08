/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- the player's body: drawn legs you see when you look down, and a real slide (Ctrl / C / pad X) ----------
// Legs are AI-drawn sprites (assets/legs.js): stand, a walk cycle, slide. They rise into view from the bottom of the
// screen as you pitch down, step in time with your movement, and stretch out in front of you for the whole slide.
const LEGS = (window.AI_LEGS || []).map((u) => { const im = new Image(); im.src = u; return im; });
const legc = document.createElement('canvas'); legc.id = 'legs'; legc.width = 320; legc.height = 180; legc.setAttribute('aria-hidden', 'true');
document.body.insertBefore(legc, gunc); const lctx = legc.getContext('2d');
function sizeLegs() { const h = Math.round((innerHeight - 104) * CFG.move.legsH); legc.style.width = Math.round(h * 320 / 180) + 'px'; legc.style.height = h + 'px'; } // Duke-3D scale: small feet at the bottom of the view
addEventListener('resize', sizeLegs); sizeLegs();

let slideT = 0, slideCd = 0; const slideV = new T.Vector3();
function trySlide() {
  const M = CFG.move; if (state !== 'play' || player.dead || slideCd > 0 || slideT > 0) return;
  if (player.pos.y - floorAt(player.pos.x, player.pos.z) > 0.05) { if (!player.pound && player.pos.y - floorAt(player.pos.x, player.pos.z) > CFG.player.poundMinH) { player.pound = true; player.vy = -CFG.player.poundSpeed; sfx.whoosh(); } return; } // in the air: slam down (ground pound)
  const f = (keys.KeyW ? 1 : 0) - (keys.KeyS ? 1 : 0) - pad.y - tch.y, s = (keys.KeyD ? 1 : 0) - (keys.KeyA ? 1 : 0) + pad.x + tch.x;
  slideV.set(s, 0, -f); if (slideV.lengthSq() < 0.01) slideV.set(0, 0, -1); // standing still: slide forward
  slideV.normalize().applyAxisAngle(_v2.set(0, 1, 0), player.yaw).multiplyScalar(Math.max(M.slideSpeed, player.vel.length() * 1.3));
  slideT = M.slideTime; slideCd = M.slideCd; sfx.whoosh(); sfx.hzsweep(0.35); shake = Math.max(shake, 0.06);
}
const slideK = () => (slideT > 0 ? Math.min(1, (CFG.move.slideTime - slideT) / 0.08, slideT / 0.12) : 0); // 0 standing, 1 fully down
function updateSlide(dt) {
  slideCd = Math.max(0, slideCd - dt); if (slideT <= 0) return;
  slideT -= dt; const k = Math.max(0, slideT / CFG.move.slideTime);
  player.vel.copy(slideV).multiplyScalar(0.35 + 0.65 * k); // momentum bleeds off over the slide
  if (Math.random() < 0.5) sparks(_v.set(player.pos.x, player.pos.y + 0.05, player.pos.z), 1, 0xd0c0a0); // boot scuffs
}
// looking down at your feet, the gun drops out of the way (Duke 3D style); shooting brings it most of the way back
const lookDown = () => Math.max(0, Math.min(1, (-player.pitch - CFG.move.legsFrom) / (CFG.move.legsFull - CFG.move.legsFrom))); // 0 until you look nearly straight down
const gunDip = () => (introLeft > 0 ? 1 : lookDown()) * innerHeight * CFG.move.gunDip * (firing ? 0.35 : 1);
const eyeHeight = () => CFG.player.eye - (CFG.player.eye - CFG.move.slideEye) * slideK();

function drawLegs() {
  const im = LEGS; if (!im.length || !im[0].complete) { legc.style.visibility = 'hidden'; return; }
  const sliding = slideT > 0, spd = player.vel.length(), look = lookDown();
  const show = sliding ? Math.max(look, slideK()) : look; // the slide pose is in full view whichever way you look
  legc.style.visibility = show > 0.02 && !player.dead && state === 'play' ? 'visible' : 'hidden'; if (legc.style.visibility === 'hidden') return;
  const nw = im.length - 2, fr = sliding ? im.length - 1 : spd > 1.2 ? 1 + (Math.floor(bob * nw / (2 * Math.PI)) % nw + nw) % nw : 0; // frames: stand, the walk cycle (any length, stepped by the head-bob clock), slide
  if (legc.dataset.f != fr && im[fr] && im[fr].complete && im[fr].naturalWidth) { legc.dataset.f = fr; lctx.clearRect(0, 0, 320, 180); lctx.drawImage(im[fr], 0, 0, 320, 180); } // a frame counts as shown only once its image has loaded
  const h = parseFloat(legc.style.height) || 180, side = Math.max(-1, Math.min(1, player.vel.clone().applyAxisAngle(_v2.set(0, 1, 0), -player.yaw).x / 6)); // strafing leans the legs
  const lie = sliding ? slideK() : 0; // sliding: the frame drops and flattens so the outstretched leg lies along the floor, below the horizon
  legc.style.transformOrigin = '50% 100%';
  legc.style.transform = `translate(calc(-50% + ${(side * 30).toFixed(0)}px), ${((1 - show) * h * 0.9 + h * CFG.move.legsSink * (1 - lie) + lie * h * CFG.move.slideDrop).toFixed(0)}px) rotate(${(-side * 4).toFixed(1)}deg) scaleY(${(1 - lie * CFG.move.slideFlat).toFixed(2)})`;
}
