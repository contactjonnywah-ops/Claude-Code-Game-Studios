/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- voxel bodies ----------
const voxGeo = new T.BoxGeometry(VOX * 0.96, VOX * 0.96, VOX * 0.96), voxMat = new T.MeshBasicMaterial({ visible: false }); // hit volume only; sprites draw the body
// ---------- enemy art: painted 2D sprites (Doom-era style), one layer per body part ----------
// The art is painted here, then baked into the voxel body (shape + colours), so hits, gibs and limb loss
// match exactly what the sprite shows. Metres in, pixels out: 1 px = SRES m, feet at y = 0, front view.
const SRES = 0.0125, SX0 = -0.55, SX1 = 0.55, SY1 = 1.95;
const SW = Math.round((SX1 - SX0) / SRES), SH = Math.round(SY1 / SRES);
// [part, joint pivot (m), sprite plane depth] — later entries draw in front
// sprite planes sit on their joint's depth (tiny offsets only set draw order) so rotating a limb never pulls it off the body
const PARTS = [['legL', [-0.12, 0.86, 0], 0], ['legR', [0.12, 0.86, 0], 0], ['torso', [0, 0.85, 0], 0.02], ['armL', [-0.3, 1.38, 0], 0.05], ['armR', [0.3, 1.38, 0], 0.04], ['head', [0, 1.46, 0], 0.03]];
const PX = (x) => (x - SX0) / SRES, PY = (y) => (SY1 - y) / SRES;
const rgb = (hex, k = 1) => `rgb(${Math.min(255, ((hex >> 16) & 255) * k) | 0},${Math.min(255, ((hex >> 8) & 255) * k) | 0},${Math.min(255, (hex & 255) * k) | 0})`;
const BANDS = [[0, 0.32], [0.16, 0.62], [0.36, 1.12], [0.58, 0.92], [0.84, 0.58], [1, 0.3]];
function bandGrad(g, x0, y0, x1, y1, hex) { const gr = g.createLinearGradient(x0, y0, x1, y1); BANDS.forEach(([t, k]) => gr.addColorStop(t, rgb(hex, k))); return gr; }
// tapered capsule, shaded like a cylinder lit from the upper left
function limb(g, a, b, ra, rb, hex) {
  const ax = PX(a[0]), ay = PY(a[1]), bx = PX(b[0]), by = PY(b[1]), Ra = ra / SRES, Rb = rb / SRES;
  const l = Math.hypot(bx - ax, by - ay) || 1, nx = -(by - ay) / l, ny = (bx - ax) / l, R = Math.max(Ra, Rb), s = nx + ny >= 0 ? 1 : -1, mx = (ax + bx) / 2, my = (ay + by) / 2;
  g.fillStyle = bandGrad(g, mx - nx * R * s, my - ny * R * s, mx + nx * R * s, my + ny * R * s, hex);
  g.beginPath(); g.moveTo(ax + nx * Ra, ay + ny * Ra); g.lineTo(bx + nx * Rb, by + ny * Rb); g.lineTo(bx - nx * Rb, by - ny * Rb); g.lineTo(ax - nx * Ra, ay - ny * Ra); g.fill();
  g.beginPath(); g.arc(ax, ay, Ra, 0, 7); g.fill(); g.beginPath(); g.arc(bx, by, Rb, 0, 7); g.fill();
}
function ball(g, x, y, rx, ry, hex, lit = 1) {
  const cx = PX(x), cy = PY(y), Rx = rx / SRES, Ry = ry / SRES, gr = g.createRadialGradient(cx - Rx * 0.35, cy - Ry * 0.4, 0, cx, cy, Math.max(Rx, Ry) * 1.15);
  [[0, 1.2 * lit], [0.45, 0.92], [0.8, 0.6], [1, 0.32]].forEach(([t, k]) => gr.addColorStop(t, rgb(hex, k)));
  g.fillStyle = gr; g.beginPath(); g.ellipse(cx, cy, Rx, Ry, 0, 0, 7); g.fill();
}
function slab(g, pts, hex) { // polygon shaded across its width
  const xs = pts.map((p) => PX(p[0])), ys = pts.map((p) => PY(p[1])), x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys);
  g.fillStyle = bandGrad(g, x0, y0, x1, y0 + (x1 - x0) * 0.25, hex); g.beginPath(); pts.forEach((p, i) => g.lineTo(PX(p[0]), PY(p[1]))); g.fill();
}
function stroke(g, pts, hex, w = 1, k = 1) { g.strokeStyle = rgb(hex, k); g.lineWidth = w; g.beginPath(); pts.forEach((p) => g.lineTo(PX(p[0]), PY(p[1]))); g.stroke(); }
function dot(g, x, y, hex, k = 1, s = 1) { g.fillStyle = rgb(hex, k); g.fillRect(PX(x) | 0, PY(y) | 0, s, s); }
// decorate only where the layer is already painted: camo, blood, stubble, tears
function onto(g, fn) { g.save(); g.globalCompositeOperation = 'source-atop'; fn(); g.restore(); }
function smear(g, x, y, r, n, hex = 0x6a0808) {
  onto(g, () => { for (let k = 0; k < n; k++) { const a = srand() * 6.28, d = srand() * r; ball(g, x + Math.cos(a) * d, y + Math.sin(a) * d * 1.3, r * (0.15 + srand() * 0.3), r * (0.15 + srand() * 0.35), hex, 0.9); }
    g.fillStyle = rgb(hex, 0.8); for (let k = 0; k < 3; k++) g.fillRect(PX(x + (srand() - 0.5) * r) | 0, PY(y) | 0, 1, (r / SRES) * (1 + srand() * 2) | 0); });
}
function camo(g, x0, y0, x1, y1, hex, n) { onto(g, () => { for (let k = 0; k < n; k++) { g.fillStyle = rgb(hex); g.beginPath(); g.ellipse(PX(x0 + srand() * (x1 - x0)), PY(y0 + srand() * (y1 - y0)), 2 + srand() * 4, 1.5 + srand() * 3, srand() * 3, 0, 7); g.fill(); } }); }

const ART = {
  // security trooper: olive helmet with goggles, plated vest and pouches, rolled sleeves, rifle across the body
  gunner(G) {
    const pants = 0x464a36, boot = 0x211a13, vest = 0x515a36, cloth = 0x6e6449, skin = 0xa86e4a, glove = 0x2a2520;
    for (const s of [-1, 1]) {
      const g = G(s < 0 ? 'legL' : 'legR');
      limb(g, [s * 0.13, 0.86], [s * 0.145, 0.48], 0.13, 0.1, pants); limb(g, [s * 0.145, 0.48], [s * 0.15, 0.15], 0.1, 0.078, pants);
      camo(g, s * 0.03, 0.15, s * 0.27, 0.86, 0x30331f, 14);
      stroke(g, [[s * 0.2, 0.7], [s * 0.15, 0.64]], pants, 1, 0.55); stroke(g, [[s * 0.09, 0.32], [s * 0.15, 0.28]], pants, 1, 0.55);
      ball(g, s * 0.15, 0.47, 0.085, 0.075, 0x2c2c2a); stroke(g, [[s * 0.08, 0.47], [s * 0.22, 0.47]], 0x111111, 1);
      limb(g, [s * 0.15, 0.17], [s * 0.155, 0.07], 0.088, 0.088, boot); ball(g, s * 0.16, 0.05, 0.115, 0.055, boot);
      for (let k = 0; k < 3; k++) stroke(g, [[s * 0.12, 0.13 + k * 0.025], [s * 0.19, 0.13 + k * 0.025]], 0x5a4a38, 1);
    }
    let g = G('torso');
    slab(g, [[-0.21, 0.8], [0.21, 0.8], [0.2, 1.0], [0.27, 1.27], [0.3, 1.42], [0.09, 1.48], [-0.09, 1.48], [-0.3, 1.42], [-0.27, 1.27], [-0.2, 1.0]], cloth);
    slab(g, [[-0.22, 0.9], [0.22, 0.9], [0.25, 1.3], [0.17, 1.43], [0.07, 1.37], [-0.07, 1.37], [-0.17, 1.43], [-0.25, 1.3]], vest);
    for (const y of [1.12, 1.24]) stroke(g, [[-0.22, y], [0.22, y]], vest, 1, 0.5);
    for (const x of [-0.16, -0.055, 0.055, 0.16]) { slab(g, [[x - 0.045, 0.93], [x + 0.045, 0.93], [x + 0.045, 1.04], [x - 0.045, 1.04]], 0x3d4529); stroke(g, [[x - 0.045, 1.02], [x + 0.045, 1.02]], 0x1c2012, 1); dot(g, x, 1.015, 0x9a8a50); }
    for (const s of [-1, 1]) stroke(g, [[s * 0.15, 1.43], [s * 0.11, 0.92]], 0x2a2a1c, 2);
    slab(g, [[-0.21, 0.84], [0.21, 0.84], [0.21, 0.9], [-0.21, 0.9]], 0x2a2218); slab(g, [[-0.03, 0.845], [0.03, 0.845], [0.03, 0.895], [-0.03, 0.895]], 0xa89650);
    limb(g, [-0.08, 1.46], [0.08, 1.46], 0.03, 0.03, cloth);
    smear(g, 0.08, 1.2, 0.07, 6); smear(g, -0.14, 1.02, 0.05, 4);
    // left arm supports the rifle's handguard
    g = G('armL');
    ball(g, -0.32, 1.35, 0.12, 0.1, vest); limb(g, [-0.34, 1.32], [-0.38, 1.1], 0.095, 0.085, cloth);
    stroke(g, [[-0.43, 1.14], [-0.33, 1.12]], cloth, 1, 0.5);
    limb(g, [-0.38, 1.1], [-0.15, 1.2], 0.078, 0.064, skin); stroke(g, [[-0.33, 1.13], [-0.2, 1.18]], skin, 1, 0.7);
    ball(g, -0.12, 1.2, 0.062, 0.055, glove);
    // right arm on the grip, rifle (sprite-only prop) drawn underneath it
    const p = G('armR', true);
    limb(p, [0.43, 0.84], [0.3, 0.94], 0.055, 0.05, 0x5a3418); limb(p, [0.3, 0.94], [0.02, 1.12], 0.05, 0.045, 0x3a3f46);
    stroke(p, [[0.3, 0.98], [0.03, 1.15]], 0x9aa4b0, 1); limb(p, [0.08, 1.06], [0.14, 0.92], 0.03, 0.026, 0x2a2e34);
    limb(p, [0.02, 1.12], [-0.24, 1.26], 0.034, 0.03, 0x4a5058); limb(p, [-0.24, 1.26], [-0.46, 1.36], 0.016, 0.016, 0x22252a);
    for (let k = 0; k < 4; k++) dot(p, -0.05 - k * 0.05, 1.17 + k * 0.026, 0x0e0f11, 1, 2);
    g = G('armR');
    ball(g, 0.32, 1.35, 0.12, 0.1, vest); limb(g, [0.34, 1.32], [0.39, 1.08], 0.095, 0.085, cloth);
    limb(g, [0.39, 1.08], [0.22, 0.97], 0.078, 0.064, skin); ball(g, 0.2, 0.97, 0.062, 0.055, glove);
    smear(g, 0.36, 1.18, 0.04, 3);
    g = G('head');
    limb(g, [0, 1.44], [0, 1.53], 0.065, 0.065, skin);
    ball(g, 0, 1.6, 0.112, 0.13, skin); ball(g, 0, 1.545, 0.1, 0.07, skin, 0.9);
    ball(g, -0.115, 1.6, 0.02, 0.035, skin); ball(g, 0.115, 1.6, 0.02, 0.035, skin);
    onto(g, () => { for (let k = 0; k < 60; k++) dot(g, (srand() - 0.5) * 0.18, 1.5 + srand() * 0.07, 0x2a1a10, 0.9); });
    ball(g, 0, 1.7, 0.15, 0.115, vest); limb(g, [-0.15, 1.645], [0.15, 1.645], 0.024, 0.024, 0x3a4226);
    ball(g, -0.05, 1.725, 0.036, 0.028, 0x3ab8cc, 1.3); ball(g, 0.05, 1.725, 0.036, 0.028, 0x3ab8cc, 1.3); stroke(g, [[-0.14, 1.72], [0.14, 1.72]], 0x1a1a14, 1);
    ball(g, -0.045, 1.6, 0.026, 0.016, 0x2a1810); ball(g, 0.045, 1.6, 0.026, 0.016, 0x2a1810); dot(g, -0.045, 1.6, 0xff3a1a); dot(g, 0.045, 1.6, 0xff3a1a);
    stroke(g, [[0, 1.595], [-0.012, 1.56]], skin, 1, 0.6); stroke(g, [[-0.04, 1.53], [0.04, 1.53]], 0x2a0a06, 1);
    smear(g, 0.06, 1.62, 0.025, 3);
  },
  // mutant contestant: grey-green brute, open jaw, torn orange jumpsuit tied at the waist, claws
  grunt(G) {
    const skin = 0x76865a, suit = 0xc0561a, bone = 0xe2dac4;
    for (const s of [-1, 1]) {
      const g = G(s < 0 ? 'legL' : 'legR');
      limb(g, [s * 0.13, 0.86], [s * 0.145, 0.48], 0.135, 0.1, suit); limb(g, [s * 0.145, 0.48], [s * 0.15, 0.17], 0.1, 0.08, suit);
      onto(g, () => { ball(g, s * 0.16, 0.6, 0.05, 0.07, skin); ball(g, s * 0.12, 0.3, 0.04, 0.05, skin); });
      stroke(g, [[s * 0.2, 0.72], [s * 0.14, 0.66]], suit, 1, 0.5); stroke(g, [[s * 0.1, 0.4], [s * 0.18, 0.36]], suit, 1, 0.5);
      limb(g, [s * 0.15, 0.18], [s * 0.155, 0.07], 0.07, 0.07, skin); ball(g, s * 0.16, 0.045, 0.11, 0.05, skin);
      for (let k = 0; k < 3; k++) dot(g, s * (0.1 + k * 0.05), 0.012, bone, 1, 2);
      smear(g, s * 0.15, 0.25, 0.05, 4);
    }
    let g = G('torso');
    slab(g, [[-0.2, 0.8], [0.2, 0.8], [0.19, 1.0], [0.28, 1.26], [0.32, 1.42], [0.09, 1.48], [-0.09, 1.48], [-0.32, 1.42], [-0.28, 1.26], [-0.19, 1.0]], skin);
    ball(g, -0.1, 1.3, 0.12, 0.075, skin, 1.1); ball(g, 0.1, 1.3, 0.12, 0.075, skin, 1.1);
    for (let r = 0; r < 3; r++) for (const s of [-1, 1]) ball(g, s * 0.045, 1.17 - r * 0.065, 0.042, 0.029, skin, 1.05);
    dot(g, 0, 0.97, 0x2a3020, 1, 2);
    ball(g, 0.18, 1.1, 0.055, 0.085, 0x4a0606); for (let k = 0; k < 4; k++) stroke(g, [[0.14, 1.05 + k * 0.035], [0.22, 1.06 + k * 0.035]], bone, 1);
    stroke(g, [[-0.22, 1.36], [-0.05, 1.02]], 0x2a0a06, 1); for (let k = 0; k < 6; k++) { const t = k / 5, x = -0.22 + 0.17 * t, y = 1.36 - 0.34 * t; stroke(g, [[x - 0.02, y - 0.01], [x + 0.02, y + 0.01]], 0x2a1a10, 1); }
    slab(g, [[-0.21, 0.8], [0.21, 0.8], [0.21, 0.93], [-0.21, 0.93]], suit); limb(g, [-0.2, 0.92], [0.04, 0.87], 0.035, 0.03, suit); limb(g, [0.04, 0.87], [0.1, 0.78], 0.03, 0.025, suit);
    smear(g, -0.06, 1.24, 0.08, 7); smear(g, 0.12, 0.9, 0.05, 4);
    for (const s of [-1, 1]) {
      g = G(s < 0 ? 'armL' : 'armR');
      ball(g, s * 0.33, 1.35, 0.125, 0.11, skin, 1.1); limb(g, [s * 0.35, 1.32], [s * 0.39, 1.08], 0.1, 0.085, skin);
      limb(g, [s * 0.39, 1.08], [s * 0.4, 0.86], 0.085, 0.07, skin); ball(g, s * 0.4, 0.8, 0.075, 0.07, skin);
      stroke(g, [[s * 0.37, 1.25], [s * 0.4, 1.12], [s * 0.38, 1.0]], 0x3a4a2a, 1);
      for (let k = -1; k <= 1; k++) stroke(g, [[s * 0.4 + k * 0.03, 0.75], [s * 0.4 + k * 0.035, 0.68]], bone, 2);
      smear(g, s * 0.4, 0.92, 0.07, 6);
    }
    g = G('head');
    limb(g, [0, 1.44], [0, 1.53], 0.075, 0.075, skin);
    ball(g, 0, 1.66, 0.13, 0.15, skin); ball(g, -0.125, 1.63, 0.025, 0.04, skin); ball(g, 0.125, 1.63, 0.025, 0.04, skin);
    limb(g, [-0.09, 1.69], [0.09, 1.69], 0.028, 0.028, 0x5a6a42);
    ball(g, -0.05, 1.655, 0.028, 0.02, 0xff3010, 1.4); ball(g, 0.05, 1.655, 0.028, 0.02, 0xff3010, 1.4); dot(g, -0.055, 1.66, 0xffe0a0); dot(g, 0.045, 1.66, 0xffe0a0);
    dot(g, -0.012, 1.61, 0x1a2010, 1, 1); dot(g, 0.01, 1.61, 0x1a2010, 1, 1);
    ball(g, 0, 1.55, 0.075, 0.045, 0x2a0404);
    for (let k = -3; k <= 3; k++) { dot(g, k * 0.018, 1.58, k % 2 ? bone : 0xc8c0a0, 1, 1); dot(g, k * 0.018, 1.52, k % 2 ? 0xc8c0a0 : bone, 1, 1); }
    stroke(g, [[-0.08, 1.78], [0.07, 1.76]], 0x2a1a10, 1); for (let k = 0; k < 5; k++) dot(g, -0.07 + k * 0.035, 1.775, 0xa0a4a8, 1, 1);
    smear(g, 0.03, 1.5, 0.03, 3);
  },
  // the host: purple tux, white shirt, bow tie, slicked hair, giant grin, microphone
  boss(G) {
    const suit = 0x5a1a6a, skin = 0xd8a070, shirt = 0xe8e0d0;
    for (const s of [-1, 1]) {
      const g = G(s < 0 ? 'legL' : 'legR');
      limb(g, [s * 0.13, 0.86], [s * 0.14, 0.48], 0.13, 0.1, 0x3a1048); limb(g, [s * 0.14, 0.48], [s * 0.145, 0.15], 0.1, 0.08, 0x3a1048);
      stroke(g, [[s * 0.235, 0.84], [s * 0.21, 0.18]], 0x8a40a0, 1);
      limb(g, [s * 0.145, 0.15], [s * 0.15, 0.07], 0.085, 0.085, 0x101012); ball(g, s * 0.16, 0.05, 0.12, 0.055, 0x101012, 1.5);
    }
    let g = G('torso');
    slab(g, [[-0.21, 0.8], [0.21, 0.8], [0.2, 1.0], [0.27, 1.27], [0.3, 1.42], [0.09, 1.48], [-0.09, 1.48], [-0.3, 1.42], [-0.27, 1.27], [-0.2, 1.0]], suit);
    slab(g, [[-0.08, 0.92], [0.08, 0.92], [0.09, 1.44], [-0.09, 1.44]], shirt);
    for (const s of [-1, 1]) slab(g, [[s * 0.08, 1.44], [s * 0.2, 1.4], [s * 0.08, 1.0]], 0x34083e);
    for (let k = 0; k < 4; k++) dot(g, 0, 1.0 + k * 0.1, 0x222222, 1, 2);
    slab(g, [[-0.21, 0.86], [0.21, 0.86], [0.21, 0.93], [-0.21, 0.93]], 0xd4a020);
    slab(g, [[-0.08, 1.46], [0, 1.42], [0.08, 1.46], [0.08, 1.39], [0, 1.42], [-0.08, 1.39]], 0xe02040);
    slab(g, [[0.12, 1.3], [0.19, 1.3], [0.19, 1.34], [0.12, 1.34]], 0xf0f0f0);
    smear(g, -0.02, 1.15, 0.07, 6); smear(g, 0.15, 1.05, 0.05, 4);
    for (const s of [-1, 1]) {
      g = G(s < 0 ? 'armL' : 'armR', s > 0);
      if (s > 0) { limb(g, [0.42, 0.86], [0.42, 1.04], 0.022, 0.02, 0x2a2a2e); ball(g, 0.42, 1.08, 0.045, 0.05, 0x9aa4b0, 1.3); } // microphone
      g = G(s < 0 ? 'armL' : 'armR');
      ball(g, s * 0.32, 1.36, 0.12, 0.1, suit); limb(g, [s * 0.34, 1.33], [s * 0.38, 1.08], 0.095, 0.085, suit);
      limb(g, [s * 0.38, 1.08], [s * 0.4, 0.92], 0.085, 0.075, suit); limb(g, [s * 0.4, 0.92], [s * 0.405, 0.9], 0.08, 0.08, shirt);
      ball(g, s * 0.41, 0.83, 0.07, 0.07, skin);
    }
    g = G('head');
    limb(g, [0, 1.44], [0, 1.53], 0.07, 0.07, skin);
    ball(g, 0, 1.65, 0.135, 0.155, skin); ball(g, -0.13, 1.63, 0.025, 0.04, skin); ball(g, 0.13, 1.63, 0.025, 0.04, skin);
    ball(g, 0, 1.75, 0.14, 0.08, 0x1a1210, 1.4); stroke(g, [[-0.08, 1.79], [0.06, 1.8]], 0x6a5a50, 1);
    ball(g, -0.05, 1.67, 0.03, 0.022, 0xf0f0e8); ball(g, 0.05, 1.67, 0.03, 0.022, 0xf0f0e8); dot(g, -0.05, 1.67, 0x00c040, 1, 2); dot(g, 0.05, 1.67, 0x00c040, 1, 2);
    stroke(g, [[-0.08, 1.71], [-0.02, 1.7]], 0x1a1210, 2); stroke(g, [[0.02, 1.7], [0.08, 1.71]], 0x1a1210, 2);
    ball(g, 0, 1.555, 0.1, 0.05, 0x3a0606); for (let k = -5; k <= 5; k++) { dot(g, k * 0.017, 1.575, 0xf4f0e0, 1, 1); dot(g, k * 0.017, 1.535, 0xe8e4d4, 1, 1); }
    smear(g, -0.06, 1.6, 0.03, 3);
  },
  // crawler: small flayed thing on splayed legs, long clawed arms, eyeless head that is mostly mouth, spine spikes
  crawler(G) {
    const skin = 0xb48a7a, raw = 0x8a3a30, bone = 0xe2dac4;
    for (const s of [-1, 1]) {
      const g = G(s < 0 ? 'legL' : 'legR');
      limb(g, [s * 0.13, 0.86], [s * 0.3, 0.5], 0.12, 0.09, skin); limb(g, [s * 0.3, 0.5], [s * 0.2, 0.1], 0.09, 0.07, skin);
      ball(g, s * 0.22, 0.05, 0.12, 0.05, skin); for (let k = 0; k < 3; k++) dot(g, s * (0.14 + k * 0.05), 0.012, bone, 1, 2);
      stroke(g, [[s * 0.18, 0.75], [s * 0.28, 0.55]], raw, 2); smear(g, s * 0.25, 0.4, 0.05, 4);
    }
    let g = G('torso');
    slab(g, [[-0.17, 0.8], [0.17, 0.8], [0.22, 1.05], [0.34, 1.3], [0.3, 1.46], [-0.3, 1.46], [-0.34, 1.3], [-0.22, 1.05]], skin);
    onto(g, () => { for (let k = -3; k <= 3; k++) stroke(g, [[k * 0.05, 1.42], [k * 0.04, 0.85]], raw, 2, 0.9); });
    for (let i = 0; i < 5; i++) for (const s of [-1, 1]) stroke(g, [[s * 0.03, 1.3 - i * 0.06], [s * 0.2, 1.27 - i * 0.06]], bone, 1);
    for (let k = -3; k <= 3; k++) limb(g, [k * 0.08, 1.44], [k * 0.09, 1.5 + (3 - Math.abs(k)) * 0.012], 0.014, 0.005, bone);
    smear(g, 0, 1.0, 0.1, 8);
    for (const s of [-1, 1]) {
      g = G(s < 0 ? 'armL' : 'armR');
      ball(g, s * 0.33, 1.36, 0.11, 0.1, skin); limb(g, [s * 0.35, 1.33], [s * 0.45, 0.95], 0.08, 0.07, skin); limb(g, [s * 0.45, 0.95], [s * 0.42, 0.45], 0.07, 0.055, skin);
      stroke(g, [[s * 0.38, 1.25], [s * 0.45, 0.95], [s * 0.43, 0.6]], raw, 2);
      ball(g, s * 0.42, 0.4, 0.07, 0.06, skin); for (let k = -1.5; k <= 1.5; k++) stroke(g, [[s * 0.42 + k * 0.025, 0.36], [s * 0.42 + k * 0.035, 0.2]], bone, 2);
      smear(g, s * 0.42, 0.45, 0.06, 5);
    }
    g = G('head');
    ball(g, 0, 1.52, 0.135, 0.12, skin); ball(g, 0, 1.61, 0.085, 0.05, 0xd08080, 1.2);
    for (let k = 0; k < 4; k++) stroke(g, [[-0.06 + k * 0.03, 1.6], [-0.05 + k * 0.03, 1.64]], 0x8a3a40, 1);
    ball(g, 0, 1.48, 0.1, 0.065, 0x2a0404);
    for (let k = -5; k <= 5; k++) { dot(g, k * 0.017, 1.52, bone, 1, 1); dot(g, k * 0.017, 1.44, bone, 1, 1); }
    stroke(g, [[-0.09, 1.57], [-0.04, 1.56]], 0x2a0a06, 1); stroke(g, [[0.04, 1.56], [0.09, 1.57]], 0x2a0a06, 1);
    smear(g, 0.02, 1.42, 0.04, 4);
  },
  // bloater: swollen, stitched gut full of acid, pustules, tiny head in a gas mask
  bloater(G) {
    const skin = 0x9aa060, bile = 0x9adc2a, dark = 0x55602c;
    for (const s of [-1, 1]) {
      const g = G(s < 0 ? 'legL' : 'legR');
      limb(g, [s * 0.15, 0.86], [s * 0.18, 0.45], 0.16, 0.13, skin); limb(g, [s * 0.18, 0.45], [s * 0.18, 0.12], 0.13, 0.11, skin);
      ball(g, s * 0.19, 0.06, 0.14, 0.06, dark); smear(g, s * 0.18, 0.5, 0.06, 4, 0x6a9a20);
    }
    let g = G('torso');
    ball(g, 0, 1.33, 0.32, 0.16, skin); ball(g, 0, 1.06, 0.42, 0.34, skin, 1.1);
    stroke(g, [[0, 1.35], [0.02, 0.76]], 0x2a1a10, 1); for (let k = 0; k < 9; k++) stroke(g, [[-0.025, 1.3 - k * 0.06], [0.03, 1.28 - k * 0.06]], 0x2a1a10, 1);
    for (const [x, y, r] of [[-0.22, 1.18, 0.04], [0.25, 1.0, 0.05], [-0.15, 0.9, 0.035], [0.16, 1.25, 0.03], [-0.3, 1.0, 0.03], [0.08, 0.86, 0.03]]) ball(g, x, y, r, r, bile, 1.3);
    smear(g, 0.03, 0.95, 0.1, 8, 0x6a9a20); stroke(g, [[-0.3, 1.38], [0.32, 0.88]], 0x6a5a40, 3);
    for (const s of [-1, 1]) {
      g = G(s < 0 ? 'armL' : 'armR');
      ball(g, s * 0.36, 1.36, 0.12, 0.11, skin); limb(g, [s * 0.4, 1.3], [s * 0.47, 1.0], 0.11, 0.1, skin); limb(g, [s * 0.47, 1.0], [s * 0.46, 0.82], 0.1, 0.085, skin);
      ball(g, s * 0.46, 0.77, 0.075, 0.07, dark); ball(g, s * 0.45, 1.12, 0.03, 0.03, bile, 1.3);
    }
    g = G('head');
    ball(g, 0, 1.6, 0.1, 0.11, skin); ball(g, 0, 1.56, 0.085, 0.065, 0x2a2e2a);
    ball(g, -0.035, 1.58, 0.025, 0.022, bile, 1.4); ball(g, 0.035, 1.58, 0.025, 0.022, bile, 1.4); ball(g, 0, 1.5, 0.04, 0.035, 0x5a5e5a);
  },
  // riot: black riot armour, visored helmet, baton; the shield is its own sprite (drawShield)
  riot(G) {
    const armor = 0x262a33, plate = 0x3e4552, boot = 0x14110e;
    for (const s of [-1, 1]) {
      const g = G(s < 0 ? 'legL' : 'legR');
      limb(g, [s * 0.13, 0.86], [s * 0.145, 0.48], 0.13, 0.1, armor); limb(g, [s * 0.145, 0.48], [s * 0.15, 0.15], 0.1, 0.08, armor);
      ball(g, s * 0.15, 0.47, 0.09, 0.08, plate); limb(g, [s * 0.15, 0.32], [s * 0.15, 0.18], 0.085, 0.08, plate);
      limb(g, [s * 0.15, 0.16], [s * 0.155, 0.07], 0.09, 0.09, boot); ball(g, s * 0.16, 0.05, 0.115, 0.055, boot);
    }
    let g = G('torso');
    slab(g, [[-0.21, 0.8], [0.21, 0.8], [0.2, 1.0], [0.27, 1.27], [0.3, 1.42], [0.09, 1.48], [-0.09, 1.48], [-0.3, 1.42], [-0.27, 1.27], [-0.2, 1.0]], armor);
    slab(g, [[-0.2, 1.08], [0.2, 1.08], [0.23, 1.32], [-0.23, 1.32]], plate); slab(g, [[-0.16, 0.9], [0.16, 0.9], [0.17, 1.06], [-0.17, 1.06]], plate);
    slab(g, [[-0.21, 0.84], [0.21, 0.84], [0.21, 0.89], [-0.21, 0.89]], 0x111111); smear(g, 0.1, 1.2, 0.06, 5);
    for (const s of [-1, 1]) {
      g = G(s < 0 ? 'armL' : 'armR', s > 0);
      if (s > 0) limb(g, [0.38, 0.8], [0.5, 1.12], 0.022, 0.022, 0x111214); // baton
      g = G(s < 0 ? 'armL' : 'armR');
      ball(g, s * 0.32, 1.36, 0.13, 0.11, plate); limb(g, [s * 0.34, 1.32], [s * 0.38, 1.08], 0.095, 0.085, armor);
      limb(g, [s * 0.38, 1.08], [s * 0.39, 0.88], 0.085, 0.075, plate); ball(g, s * 0.39, 0.82, 0.065, 0.06, 0x1a1a1a);
    }
    g = G('head');
    limb(g, [0, 1.44], [0, 1.53], 0.065, 0.065, armor);
    ball(g, 0, 1.66, 0.15, 0.15, armor); ball(g, 0, 1.61, 0.12, 0.09, 0x7a96a8, 1.25); ball(g, -0.04, 1.63, 0.03, 0.02, 0xd8f0ff, 1.3);
    stroke(g, [[-0.15, 1.7], [0.15, 1.7]], plate, 2);
  },
};
ART.bomber = ART.ginger = ART.chef = ART.butcher = ART.grunt; // the suicide bomber wears the old painted grunt art for now (no AI sprites for it)
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
function finish(cv) { // hard alpha, ordered dither + posterise (Doom palette feel), darkened rim, grain
  const g = cv.getContext('2d'), im = g.getImageData(0, 0, SW, SH), d = im.data, a = new Uint8Array(SW * SH);
  for (let q = 0; q < a.length; q++) a[q] = d[q * 4 + 3] > 100 ? 1 : 0;
  for (let q = 0; q < a.length; q++) {
    if (!a[q]) { d[q * 4 + 3] = 0; continue; }
    const i = q % SW, j = (q / SW) | 0, edge = !a[q - 1] || !a[q + 1] || !a[q - SW] || !a[q + SW], t = (BAYER[(j & 3) * 4 + (i & 3)] / 16 - 0.5) * 14 + (srand() - 0.5) * 10;
    const lum = 0.3 * d[q * 4] + 0.59 * d[q * 4 + 1] + 0.11 * d[q * 4 + 2]; // grade: 35% desaturated, harder contrast, warm shadows
    for (let c = 0; c < 3; c++) { let v = lum + (d[q * 4 + c] - lum) * 0.65; v = 128 + (v - 128) * 1.25 - 14 + (c === 0 ? 6 : c === 2 ? -6 : 0); v += t; if (edge) v *= 0.5; d[q * 4 + c] = Math.max(0, Math.round(v / 10) * 10); }
    d[q * 4 + 3] = 255;
  }
  g.putImageData(im, 0, 0);
}
// the skeleton behind every torso: shows through when the flesh is shot away
function drawSkeleton(g) {
  const bone = 0xd8ccb0;
  for (let y = 0.84; y < 1.5; y += 0.045) ball(g, 0, y, 0.032, 0.021, bone);
  for (const s of [-1, 1]) { ball(g, s * 0.11, 0.9, 0.1, 0.07, bone); ball(g, s * 0.11, 0.89, 0.04, 0.03, 0x3a0606); limb(g, [s * 0.02, 1.44], [s * 0.26, 1.42], 0.017, 0.016, bone); }
  for (let i = 0; i < 7; i++) {
    const y = 1.36 - i * 0.055, w = 0.21 - Math.abs(i - 2) * 0.013;
    for (const s of [-1, 1]) { limb(g, [s * 0.02, y], [s * w * 0.75, y + 0.025], 0.014, 0.012, bone); limb(g, [s * w * 0.75, y + 0.025], [s * w, y - 0.035], 0.012, 0.011, bone); limb(g, [s * w, y - 0.035], [s * w * 0.82, y - 0.085], 0.011, 0.009, bone); }
  }
  limb(g, [0, 1.42], [0, 1.12], 0.022, 0.016, bone);
  smear(g, 0, 1.2, 0.14, 10); smear(g, 0.06, 0.95, 0.06, 4); smear(g, -0.1, 1.32, 0.05, 4);
}
// AI-drawn sprites (assets/enemies.js, data URIs so canvases stay readable from file://) replace the painted
// art where present. The painted layers still decide which body part owns each pixel: every AI pixel goes to the
// part whose painted pixels are nearest, so wounds, limb loss and the voxel bake work unchanged.
const AI_IMG = {};
for (const [k, uri] of Object.entries(window.AI_ENEMY || {})) { const im = new Image(); im.src = uri; AI_IMG[k] = im; }
// Pose frames (assets/frames.js): attack, pain, then a 6-frame walk cycle. Split with the same ownership as the base art, so each body
// part gets its own drawing per pose and the planes just swap pictures.
const AI_FIMG = {};
for (const [k, list] of Object.entries(window.AI_FRAMES || {})) AI_FIMG[k] = list.map((u) => { const im = new Image(); im.src = u; return im; });
const AI_AIMG = {}; // optional multi-frame attacks (assets/attack.js), played in order when the enemy strikes
for (const [k, list] of Object.entries(window.AI_ATTACK || {})) AI_AIMG[k] = list.map((u) => { const im = new Image(); im.src = u; return im; });
function alphaBox(d) { let x0 = SW, y0 = SH, x1 = -1, y1 = -1; for (let i = 0; i < SW * SH; i++) if (d[i * 4 + 3] > 110) { const x = i % SW, y = (i / SW) | 0; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; } return x1 < 0 ? null : { x0, y0, w: x1 - x0 + 1, h: y1 - y0 + 1 }; }
function ownerMap(own, d) { // pixel -> owning part, reading the template at the same relative spot within each figure's outline
  const a = alphaBox(d), b = own.box; if (!a || !b) return own;
  const m = new Int16Array(SW * SH).fill(-1);
  for (let i = 0; i < SW * SH; i++) { if (d[i * 4 + 3] <= 110) continue; const x = i % SW, y = (i / SW) | 0;
    const tx = Math.min(SW - 1, Math.max(0, Math.round(b.x0 + (x - a.x0 + 0.5) / a.w * b.w - 0.5))), ty = Math.min(SH - 1, Math.max(0, Math.round(b.y0 + (y - a.y0 + 0.5) / a.h * b.h - 0.5))); m[i] = own[ty * SW + tx]; }
  return m;
}
function splitAi(own, img, mk) {
  const N = SW * SH, c = mk(), g = c.getContext('2d'); g.drawImage(img, 0, 0); const src = g.getImageData(0, 0, SW, SH), out = {}, om = ownerMap(own, src.data);
  PARTS.forEach(([name], k) => {
    const layer = mk(), id = new ImageData(SW, SH);
    for (let i = 0; i < N; i++) if (om[i] === k && src.data[i * 4 + 3] > 110) { id.data.set(src.data.subarray(i * 4, i * 4 + 3), i * 4); id.data[i * 4 + 3] = 255; }
    layer.getContext('2d').putImageData(id, 0, 0); out[name] = layer;
  });
  return out;
}
function applyAiArt(L, img, mk) {
  const N = SW * SH, own = new Int16Array(N).fill(-1), q = [];
  let bx0 = SW, by0 = SH, bx1 = -1, by1 = -1;
  PARTS.forEach(([name], k) => { const d = L[name].body.getContext('2d').getImageData(0, 0, SW, SH).data; for (let i = 0; i < N; i++) if (d[i * 4 + 3]) { own[i] = k; q.push(i); const x = i % SW, y = (i / SW) | 0; bx0 = Math.min(bx0, x); bx1 = Math.max(bx1, x); by0 = Math.min(by0, y); by1 = Math.max(by1, y); } });
  for (let h = 0; h < q.length; h++) { // multi-source flood: nearest painted part wins
    const i = q[h], x = i % SW;
    for (const j of [x > 0 ? i - 1 : -1, x < SW - 1 ? i + 1 : -1, i - SW, i + SW]) if (j >= 0 && j < N && own[j] < 0) { own[j] = own[i]; q.push(j); }
  }
  own.box = bx1 < 0 ? null : { x0: bx0, y0: by0, w: bx1 - bx0 + 1, h: by1 - by0 + 1 }; // the painted template's outline
  const c = mk(), g = c.getContext('2d'); g.drawImage(img, 0, 0); const src = g.getImageData(0, 0, SW, SH), om = ownerMap(own, src.data);
  PARTS.forEach(([name], k) => {
    const layer = mk(), id = new ImageData(SW, SH);
    for (let i = 0; i < N; i++) if (om[i] === k && src.data[i * 4 + 3] > 110) { id.data.set(src.data.subarray(i * 4, i * 4 + 3), i * 4); id.data[i * 4 + 3] = 255; }
    layer.getContext('2d').putImageData(id, 0, 0); L[name].body = layer; L[name].prop = mk();
  });
  return own;
}
const ENEMY_ART = {};
function enemyArt(type) {
  if (ENEMY_ART[type]) return ENEMY_ART[type];
  seed = 1000 + type.length * 77; // deterministic art per type
  const L = {}, mk = () => { const c = document.createElement('canvas'); c.width = SW; c.height = SH; return c; };
  for (const [name] of PARTS) L[name] = { body: mk(), prop: mk() };
  ART[type]((n, prop) => L[n][prop ? 'prop' : 'body'].getContext('2d'));
  L.skel = mk(); drawSkeleton(L.skel.getContext('2d')); finish(L.skel);
  if (AI_IMG[type] && AI_IMG[type].complete) {
    const own = applyAiArt(L, AI_IMG[type], mk), F = AI_FIMG[type];
    if (F && F.every((im) => im.complete && im.naturalWidth)) L.frames = F.map((im) => { const o = splitAi(own, im, mk); for (const n in o) finish(o[n]); return o; });
    const A = AI_AIMG[type]; if (L.frames && A && A.every((im) => im.complete && im.naturalWidth)) L.atk = A.map((im) => { const o = splitAi(own, im, mk); for (const n in o) finish(o[n]); return o; });
  }
  for (const n in L) { if (n === 'skel' || n === 'frames' || n === 'atk') continue; finish(L[n].body); finish(L[n].prop); L[n].data = L[n].body.getContext('2d').getImageData(0, 0, SW, SH).data; }
  return (ENEMY_ART[type] = L);
}
// Bake a part's painted layer into voxels: every 6x6 px cell that is mostly painted becomes a column,
// as deep as an elliptical cross-section of that row; the front/back voxels take the sprite's colour, the rest is meat.
const TEMPLATES = {};
function template(type) {
  if (TEMPLATES[type]) return TEMPLATES[type];
  const L = enemyArt(type), C = Math.round(VOX / SRES), tor = L.torso.data;
  return (TEMPLATES[type] = PARTS.map(([name, pv]) => {
    const d = L[name].data, loc = [], col = [], colOf = [], colRange = [], lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
    for (let j0 = 0; j0 + C <= SH; j0 += C) {
      let xmin = 1e9, xmax = -1;
      for (let j = j0; j < j0 + C; j++) for (let i = 0; i < SW; i++) if (d[(j * SW + i) * 4 + 3]) { xmin = Math.min(xmin, i); xmax = Math.max(xmax, i); }
      if (xmax < 0) continue;
      const hx = (xmax - xmin + 1) * SRES / 2, xc = SX0 + (xmin + xmax + 1) / 2 * SRES;
      for (let i0 = 0; i0 + C <= SW; i0 += C) {
        let n = 0, over = 0, r = 0, gg = 0, b = 0;
        for (let j = j0; j < j0 + C; j++) for (let i = i0; i < i0 + C; i++) { const q = (j * SW + i) * 4; if (!d[q + 3]) continue; n++; r += d[q]; gg += d[q + 1]; b += d[q + 2]; if (tor[q + 3]) over++; }
        if (n < C * C * 0.4) continue;
        const x = SX0 + (i0 + C / 2) * SRES, y = SY1 - (j0 + C / 2) * SRES, t = Math.min(1, Math.abs(x - xc) / hx);
        const hd = Math.max(VOX * 0.5, Math.min(0.2, hx * 0.7) * Math.sqrt(1 - t * t)), zc = name.startsWith('arm') && over > n * 0.5 ? 0.13 : 0;
        const cnt = Math.max(1, Math.round(2 * hd / VOX));
        colRange.push(loc.length / 3, loc.length / 3 + cnt);
        for (let k = 0; k < cnt; k++) {
          colOf.push(colRange.length / 2 - 1);
          const z = zc - hd + (k + 0.5) * (2 * hd / cnt), surf = k === 0 || k === cnt - 1;
          if (surf) _c.setRGB(r / n / 255, gg / n / 255, b / n / 255, T.SRGBColorSpace); else _c.setRGB(0.42, 0.03, 0.04);
          loc.push(x - pv[0], y - pv[1], z - pv[2]); col.push(_c.r, _c.g, _c.b, surf ? 1 : 0);
          lo[0] = Math.min(lo[0], x); lo[1] = Math.min(lo[1], y); lo[2] = Math.min(lo[2], z); hi[0] = Math.max(hi[0], x); hi[1] = Math.max(hi[1], y); hi[2] = Math.max(hi[2], z);
        }
      }
    }
    return { name, pivot: pv, loc: new Float32Array(loc), col, colOf: Int32Array.from(colOf), colRange: Int32Array.from(colRange), minHalf: Math.max(VOX, Math.min(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]) / 2) };
  }));
}
function makePart(tp, sp) {
  const n = tp.loc.length / 3, im = new T.InstancedMesh(voxGeo, voxMat, n), pivot = new T.Group();
  pivot.position.fromArray(tp.pivot); pivot.add(im);
  for (let i = 0; i < n; i++) {
    im.setMatrixAt(i, _m.makeTranslation(tp.loc[i * 3], tp.loc[i * 3 + 1], tp.loc[i * 3 + 2]));
    const jit = tp.col[i * 4 + 3] ? 0.92 + Math.random() * 0.16 : 0.75 + Math.random() * 0.5;
    im.setColorAt(i, _c.setRGB(tp.col[i * 4] * jit, tp.col[i * 4 + 1] * jit, tp.col[i * 4 + 2] * jit));
  }
  const part = { name: tp.name, im, pivot, loc: tp.loc, alive: new Uint8Array(n).fill(1), charred: new Uint8Array(n), count: n, total: n, colOf: tp.colOf, colRange: tp.colRange, cols: tp.colRange.length / 2, colTotal: tp.colRange.length / 2, attached: true, minHalf: tp.minHalf, joint: new T.Vector3().fromArray(tp.pivot), body: null };
  im.userData.part = part; attachSprite(part, tp, sp); return part;
}
// Remove every voxel column of `part` that has a voxel within world radius r of p — a hit goes straight
// through, like the hole punched in the sprite. Returns voxels removed. (Unit-checked in selfTest.)
const _cv = new T.Vector3(), _cw = new T.Vector3(); // carve scratch: callers may pass _v as p
function carve(part, p, r, dir, force, budget) {
  if (!part.total || !part.im.instanceColor) return 0; // a part with no voxels in this pose (e.g. the crawler's low crawl) has nothing to carve
  const mw = part.im.matrixWorld, r2 = r * r, col = part.im.instanceColor.array, sc = part.body.scale;
  let removed = 0;
  for (let i = 0; i < part.total; i++) {
    if (!part.alive[i]) continue;
    _cv.fromArray(part.loc, i * 3).applyMatrix4(mw);
    if (_cv.distanceToSquared(p) > r2) continue;
    const c = part.colOf[i]; part.cols--;
    for (let k = part.colRange[c * 2]; k < part.colRange[c * 2 + 1]; k++) {
      if (!part.alive[k]) continue;
      part.alive[k] = 0; part.count--; removed++; part.im.setMatrixAt(k, ZERO);
      if (budget.n-- > 0) {
        _cw.fromArray(part.loc, k * 3).applyMatrix4(mw);
        const f = force * (0.4 + Math.random()), ox = _cw.x - p.x, oy = _cw.y - p.y, oz = _cw.z - p.z;
        emit(GIBS, _cw.x, _cw.y, _cw.z, dir.x * f + ox * 8 + (Math.random() - .5) * 3, dir.y * f + oy * 8 + 2 + Math.random() * 4, dir.z * f + oz * 8 + (Math.random() - .5) * 3,
          VOX * sc * 0.95, _c.fromArray(col, k * 3), 0);
      }
    }
  }
  if (removed) part.im.instanceMatrix.needsUpdate = true;
  return removed;
}

// ---------- enemy sprites ----------
// Each body part shows its painted layer on a plane; the invisible voxels underneath take the hits.
// Wounds are punched into the part's sprite and severed parts fly off as spinning sprite chunks.
const SKELETONS = {};
function skeletonSprite(type) {
  if (SKELETONS[type]) return SKELETONS[type];
  const L = enemyArt(type); let c = L.skel;
  const m = document.createElement('canvas'); m.width = SW; m.height = SH; const mg = m.getContext('2d'); mg.drawImage(L.torso.body, 0, 0); // the torso area every standing pose covers
  mg.globalCompositeOperation = 'destination-in'; for (const f of (L.frames || []).slice(0, 8)) mg.drawImage(f.torso, 0, 0); // attack, pain, walk; so no bone shows past a walking torso
  if (AI_IMG[type] && AI_IMG[type].complete) { // AI art: stretch the bones to this figure's own torso, not the painted template's
    const sb = alphaBox(c.getContext('2d').getImageData(0, 0, SW, SH).data), tb = alphaBox(mg.getImageData(0, 0, SW, SH).data);
    if (sb && tb) { const f = document.createElement('canvas'); f.width = SW; f.height = SH; const fg = f.getContext('2d'); fg.imageSmoothingEnabled = false;
      fg.drawImage(c, sb.x0, sb.y0, sb.w, sb.h, tb.x0 + tb.w * 0.02, tb.y0 + tb.h * 0.1, tb.w * 0.96, tb.h * 0.88); c = f; } }
  const cg = c.getContext('2d');
  cg.globalCompositeOperation = 'destination-in'; cg.drawImage(m, 0, 0); cg.globalCompositeOperation = 'source-over'; // bones only inside that outline
  const d = cg.getImageData(0, 0, SW, SH).data; let i0 = SW, j0 = SH, i1 = -1, j1 = -1;
  for (let q = 0; q < SW * SH; q++) if (d[q * 4 + 3]) { const i = q % SW, j = (q / SW) | 0; i0 = Math.min(i0, i); i1 = Math.max(i1, i); j0 = Math.min(j0, j); j1 = Math.max(j1, j); }
  const w = i1 - i0 + 1, h = j1 - j0 + 1, cv = document.createElement('canvas'); cv.width = w; cv.height = h; cv.getContext('2d').drawImage(c, -i0, -j0);
  const tex = new T.CanvasTexture(cv); tex.magFilter = T.NearestFilter; tex.minFilter = T.LinearMipmapLinearFilter; tex.colorSpace = T.SRGBColorSpace; // mipmaps stop distant shimmer
  return (SKELETONS[type] = { tex, w: w * SRES, h: h * SRES, cx: SX0 + (i0 + w / 2) * SRES, cy: SY1 - (j0 + h / 2) * SRES });
}
// sits just behind the torso sprite; holes punched in the torso reveal it
function attachSkeleton(part, sk) {
  const pl = new T.Mesh(new T.PlaneGeometry(sk.w, sk.h), new T.MeshBasicMaterial({ map: sk.tex, alphaTest: 0.5, side: T.DoubleSide }));
  pl.position.set(sk.cx - part.joint.x, sk.cy - part.joint.y, 0.008 - part.joint.z); part.im.add(pl); part.skel = pl;
}
const SPRITE_PARTS = {}, DEATH_N = 4; // drawn frames per type: [attack, pain, walk x6, death x4]
function spriteParts(type) {
  if (SPRITE_PARTS[type]) return SPRITE_PARTS[type];
  const L = enemyArt(type);
  return (SPRITE_PARTS[type] = PARTS.map(([name, , z]) => {
    const full = document.createElement('canvas'); full.width = SW; full.height = SH; const fg = full.getContext('2d');
    fg.drawImage(L[name].prop, 0, 0); fg.drawImage(L[name].body, 0, 0);
    const all = [full, ...(L.frames || []).map((f) => f[name]), ...(L.atk || []).map((f) => f[name])]; let i0 = SW, j0 = SH, i1 = -1, j1 = -1;
    for (const c of all) { const d = c.getContext('2d').getImageData(0, 0, SW, SH).data;
      for (let q = 0; q < SW * SH; q++) if (d[q * 4 + 3]) { const i = q % SW, j = (q / SW) | 0; i0 = Math.min(i0, i); i1 = Math.max(i1, i); j0 = Math.min(j0, j); j1 = Math.max(j1, j); } }
    if (i1 < 0) { i0 = j0 = 0; i1 = j1 = 0; }
    const w = i1 - i0 + 1, h = j1 - j0 + 1, crop = (c) => { const cv = document.createElement('canvas'); cv.width = w; cv.height = h; cv.getContext('2d').drawImage(c, -i0, -j0); return cv; };
    const cvs = all.map(crop), bb = cvs.map((c) => { const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; let x0 = c.width, y0 = c.height, x1 = -1, y1 = -1;
      for (let q = 0; q < c.width * c.height; q++) if (d[q * 4 + 3]) { const x = q % c.width, y = (q / c.width) | 0; x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
      return x1 < 0 ? null : { x: x0, y: y0, w: x1 - x0 + 1, h: y1 - y0 + 1 }; }); // where this part sits in each pose, for carrying wounds between poses
    const N = (window.AI_SEQ_N || {})[type], seq = N && L.frames && {}; if (seq) { let at = 1; for (const k in N) { seq[k] = [at, N[k]]; at += N[k]; } } // full animation sets: name -> [first frame, count]; frames below nStand (idle, walk) fit the bone layer
    return { canvas: cvs[0], frames: cvs, bb, seq, nStand: seq ? seq.run[0] : 9, nDeath: !seq && (L.frames || []).length >= 8 + DEATH_N ? DEATH_N : 0, nAtk: (L.atk || []).length, w: w * SRES, h: h * SRES, cx: SX0 + (i0 + w / 2) * SRES, cy: SY1 - (j0 + h / 2) * SRES, z };
  }));
}
const sprTex = (cv) => { const t = new T.CanvasTexture(cv); t.magFilter = T.NearestFilter; t.minFilter = T.LinearMipmapLinearFilter; t.colorSpace = T.SRGBColorSpace; return t; }; // mipmaps stop distant shimmer
const sharedTex = (sp) => sp.tex || (sp.tex = sp.frames.map(sprTex));
function attachSprite(part, tp, sp) { // every enemy starts on the type's shared, already-uploaded pose textures; nothing is copied or uploaded per spawn
  const tx = sharedTex(sp), pl = new T.Mesh(sp.geo || (sp.geo = new T.PlaneGeometry(sp.w, sp.h)), new T.MeshBasicMaterial({ map: tx[0], alphaTest: 0.5, side: T.DoubleSide }));
  pl.position.set(sp.cx - tp.pivot[0], sp.cy - tp.pivot[1], sp.z - tp.pivot[2]); part.im.add(pl);
  part.spr = { shared: sp, cvs: sp.frames, bb: sp.bb, nDeath: sp.nDeath, nAtk: sp.nAtk, seq: sp.seq, nStand: sp.nStand, f: 0, tex: tx[0], src: sp, w: sp.w, h: sp.h, cw: sp.frames[0].width, ch: sp.frames[0].height }; part.plane = pl;
}
function ownSprite(part) { // first wound: this enemy gets its own canvases to paint on (the shared ones stay clean)
  const S = part.spr; if (!S || !S.shared) return S;
  S.cvs = S.cvs.map((f) => { const c = document.createElement('canvas'); c.width = f.width; c.height = f.height; c.getContext('2d').drawImage(f, 0, 0); return c; });
  S.gs = S.cvs.map((c) => c.getContext('2d')); S.g = S.gs[S.f]; S.tex = sprTex(S.cvs[S.f]); S.shared = null;
  if (part.plane) part.plane.material.map = S.tex; if (part.sprite) part.sprite.material.map = S.tex; return S;
}
function blob(g, x, y, r, col) { g.fillStyle = col; g.beginPath(); for (let k = 0; k < 10; k++) { const a = k / 10 * 6.283, rr = r * (0.7 + Math.random() * 0.45); g.lineTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr); } g.fill(); }
// Punch a wound into a part's sprite where a hit landed: meat rim, blood drips, see-through core.
function wound(part, p, r, light) { // light: a bullet wound (dark entry mark and a trickle), no hole punched through
  const pl = part.plane; if (!part.spr || !pl.parent) return; const S = ownSprite(part);
  _cv.copy(p); pl.worldToLocal(_cv);
  const x0 = (_cv.x / S.w + 0.5) * S.cw, y0 = (0.5 - _cv.y / S.h) * S.ch, rp0 = r / part.body.scale / SRES, B = S.bb || [], b0 = B[S.f];
  S.gs.forEach((g, fi) => { const b = B[fi], m = b0 && b && fi !== S.f; // map the hit from the pose on screen to the same place on the part in every other pose
  const x = m ? b.x + (x0 - b0.x) / b0.w * b.w : x0, y = m ? b.y + (y0 - b0.y) / b0.h * b.h : y0, rp = m ? rp0 * Math.sqrt(b.w * b.h / (b0.w * b0.h)) : rp0;
  g.globalCompositeOperation = 'source-atop';
  if (light) { g.fillStyle = '#2a0202'; g.fillRect(x - 1 | 0, y - 1 | 0, 2, 2);
    if (GORE()) { g.fillStyle = '#7a0a0a'; g.fillRect(x - 2 | 0, y - 1 | 0, 1, 2); g.fillRect(x + 1 | 0, y | 0, 1, 1); g.fillRect(x - 1 | 0, y + 1 | 0, 1, 2 + (Math.random() * 4 | 0)); }
    g.globalCompositeOperation = 'source-over'; return; }
  if (GORE()) {
  blob(g, x, y, rp * 1.35, '#4a0505'); blob(g, x, y, rp * 0.95, '#8a0c0c');
  for (let k = 0; k < 4; k++) { g.fillStyle = Math.random() < 0.5 ? '#c84040' : '#e8d0b0'; g.fillRect(x + (Math.random() - 0.5) * rp * 1.6 | 0, y + (Math.random() - 0.5) * rp * 1.6 | 0, 1, 1); }
  g.fillStyle = '#6a0606'; for (let k = 0; k < 2; k++) g.fillRect(x + (Math.random() - 0.5) * rp * 1.4 | 0, y | 0, 1, (rp * (1 + Math.random() * 2)) | 0);
  }
  g.globalCompositeOperation = 'destination-out'; blob(g, x, y, rp * 0.85, '#000');
  g.globalCompositeOperation = 'source-over';
  });
  S.tex.needsUpdate = true;
}
function setFrame(e, f) { // show pose f (0 base, 1 attack, 2 pain, 3+ walk cycle, then death frames, then attack frames) on every attached part that has it
  for (const p of e.list) { const S = p.spr; if (!S || S.f === f || !S.cvs[f] || !p.plane || !p.plane.parent) continue; S.f = f;
    if (p.skel) p.skel.visible = f < S.nStand && !p.body.death0; // bones fit the standing poses only (base, attack, pain, walk), not drawn deaths
    if (S.shared) { p.plane.material.map = S.shared.tex[f]; continue; } // swap to the pre-uploaded pose: no texture upload
    S.g = S.gs[f]; S.tex.image = S.cvs[f]; S.tex.needsUpdate = true; }
}
function scorch(part) {
  const S = ownSprite(part); if (!S) return; const x = Math.random() * S.cw, y = Math.random() * S.ch, r = 3 + Math.random() * 5;
  for (const g of S.gs) { g.globalCompositeOperation = 'source-atop'; blob(g, x, y, r, 'rgba(12,8,6,0.55)'); g.globalCompositeOperation = 'source-over'; }
  S.tex.needsUpdate = true;
}
// a severed part keeps its (wounded) sprite but turns into a camera-facing billboard so it reads from any angle
const HEADBOX = { grunt: [34, 12, 48, 34], gunner: [30, 1, 59, 26], bloater: [36, 60, 53, 81], crawler: [23, 97, 42, 118] }; // per type: the head's box in its 88x156 base sprite, for severed heads
function boxCanvas(img, [x0, y0, x1, y1]) { // the head cut from the base sprite inside an ellipse, so no neck or shoulders come with it
  const o = document.createElement('canvas'); o.width = x1 - x0; o.height = y1 - y0; const g = o.getContext('2d');
  g.beginPath(); g.ellipse(o.width / 2, o.height / 2, o.width / 2, o.height / 2, 0, 0, 6.283); g.clip(); g.drawImage(img, -x0, -y0); return o;
}
function headCanvas(c) { // just the head: an ellipse around the face, cutting off the neck and shoulders the head part carries
  const W = c.width, H = c.height, d = c.getContext('2d').getImageData(0, 0, W, H).data, a = (x, y) => d[(y * W + x) * 4 + 3];
  let top = 0; while (top < H - 1 && !Array.from({ length: W }, (_, x) => a(x, top)).some(Boolean)) top++;
  const fy = Math.min(H - 1, top + Math.round((H - top) * 0.3)); let x0 = W, x1 = 0; for (let x = 0; x < W; x++) if (a(x, fy)) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); }
  const hw = x1 - x0 + 1, chin = Math.min(H, top + Math.round(hw * 1.55)), o = document.createElement('canvas'); o.width = hw + 2; o.height = chin - top; const g = o.getContext('2d');
  g.beginPath(); g.ellipse(o.width / 2, o.height / 2, o.width / 2, o.height / 2, 0, 0, 6.283); g.clip(); g.drawImage(c, -(x0 - 1), -top); return o;
}
function spriteToChunk(part) {
  if (part.skel) { part.skel.parent.remove(part.skel); part.skel = null; } // the torso flies off as one piece
  const pl = part.plane; if (!pl) return; ownSprite(part);
  const head = part.name === 'head', sp = part.spr.src, box = HEADBOX[part.body.type], hc = head && (sp.headCv || (sp.headCv = box && AI_IMG[part.body.type] ? boxCanvas(AI_IMG[part.body.type], box) : headCanvas(sp.frames[0])));
  const s = new T.Sprite(new T.SpriteMaterial({ map: head ? (sp.headTex || (sp.headTex = sprTex(hc))) : part.spr.tex, alphaTest: 0.5, color: pl.material.color.getHex() < 0x303030 ? pl.material.color.clone() : 0xffffff }));
  if (head) { const k = CFG.kick.headScale * SRES; s.scale.set(hc.width * k, hc.height * k, 1); part.headR = Math.max(hc.width, hc.height) * k / 2; part.pivot.add(s); } // centred on the pivot so it rests and rolls on the floor
  else { s.position.copy(pl.position); s.scale.set(part.spr.w, part.spr.h, 1); pl.parent.add(s); }
  pl.parent.remove(pl); part.sprite = s;
}
