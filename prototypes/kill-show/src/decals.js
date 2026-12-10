/* PROTOTYPE - NOT FOR PRODUCTION */
// Built-in floor decals ('gen:' image ids for the decal piece), drawn on a canvas so they cost no download; shared by the game and the set editor.
// decalSrc(id) -> a data URL (PNG with transparency), or null for an unknown id.
'use strict';
const DECAL_GEN = {
  blood(g, S) { for (let k = 0; k < 9; k++) { const x = S / 2 + (Math.random() - 0.5) * S * 0.5, y = S / 2 + (Math.random() - 0.5) * S * 0.5, r = S * (0.08 + Math.random() * 0.16);
    g.fillStyle = `rgba(${110 + Math.random() * 40 | 0},0,0,0.85)`; g.beginPath(); g.ellipse(x, y, r, r * (0.6 + Math.random() * 0.4), Math.random() * 3, 0, 7); g.fill(); }
    for (let k = 0; k < 40; k++) { g.fillStyle = 'rgba(120,0,0,0.9)'; g.beginPath(); g.arc(S / 2 + (Math.random() - 0.5) * S * 0.9, S / 2 + (Math.random() - 0.5) * S * 0.9, Math.random() * S * 0.02 + 1, 0, 7); g.fill(); } },
  grease(g, S) { const r = g.createRadialGradient(S / 2, S / 2, 0, S / 2, S / 2, S / 2); r.addColorStop(0, 'rgba(30,24,10,0.75)'); r.addColorStop(0.6, 'rgba(50,40,15,0.45)'); r.addColorStop(1, 'rgba(50,40,15,0)'); g.fillStyle = r; g.fillRect(0, 0, S, S); },
  scorch(g, S) { const r = g.createRadialGradient(S / 2, S / 2, 0, S / 2, S / 2, S / 2); r.addColorStop(0, 'rgba(0,0,0,0.95)'); r.addColorStop(0.5, 'rgba(20,10,5,0.7)'); r.addColorStop(1, 'rgba(20,10,5,0)'); g.fillStyle = r; g.fillRect(0, 0, S, S); },
  drain(g, S) { g.fillStyle = '#2a2c30'; g.beginPath(); g.arc(S / 2, S / 2, S * 0.42, 0, 7); g.fill(); g.strokeStyle = '#6a6e76'; g.lineWidth = S * 0.04; g.stroke(); g.fillStyle = '#08090a';
    for (let k = -3; k <= 3; k++) g.fillRect(S * 0.22, S / 2 + k * S * 0.09 - S * 0.025, S * 0.56, S * 0.05); },
  hazard(g, S) { g.save(); g.beginPath(); g.rect(0, 0, S, S); g.rect(S * 0.12, S * 0.12, S * 0.76, S * 0.76); g.clip('evenodd'); g.fillStyle = '#f0c020'; g.fillRect(0, 0, S, S); g.fillStyle = '#111';
    for (let k = -S; k < S * 2; k += S * 0.16) { g.beginPath(); g.moveTo(k, 0); g.lineTo(k + S * 0.08, 0); g.lineTo(k + S * 0.08 - S, S); g.lineTo(k - S, S); g.fill(); } g.restore(); },
  splatter(g, S) { for (let k = 0; k < 70; k++) { const a = Math.random() * 6.283, d = Math.random() ** 0.6 * S * 0.45; g.fillStyle = `rgba(${130 + Math.random() * 40 | 0},0,0,0.9)`; g.beginPath(); g.arc(S / 2 + Math.cos(a) * d, S / 2 + Math.sin(a) * d, S * (0.005 + Math.random() * 0.03), 0, 7); g.fill(); } },
};
const DECAL_CACHE = {};
function decalSrc(id) {
  if (!id || !String(id).startsWith('gen:')) return null; const k = id.slice(4); if (!DECAL_GEN[k]) return null;
  if (!DECAL_CACHE[k]) { const c = document.createElement('canvas'); c.width = c.height = 256; DECAL_GEN[k](c.getContext('2d'), 256); DECAL_CACHE[k] = c.toDataURL('image/png'); }
  return DECAL_CACHE[k];
}
