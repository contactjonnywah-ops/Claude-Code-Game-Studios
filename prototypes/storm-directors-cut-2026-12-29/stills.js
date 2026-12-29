// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: stills from your own film =================
   Every time the picture cuts to a kill, one frame of it is kept, small. The last card shows six of them, tap one and it fills the frame. Nothing leaves the page. */
const reel = [], MOST = 24; let reelBusy = false;
const clockOf = s => `${s/60|0}:${String(s%60|0).padStart(2,'0')}`;
function keepStill() {
  const q = Fight.cam.film; if (!run.game || !run.play || !q?.eye || q.kept || q.dead || q.duel || reelBusy || q.t < (q.wait || 0)+.45) return; q.kept = true; reelBusy = true;
  const k = Math.min(1,640/canvas.width), s = document.createElement('canvas'); s.width = Math.round(canvas.width*k); s.height = Math.round(canvas.height*k); s.getContext('2d').drawImage(canvas,0,0,s.width,s.height);
  const at = Object.keys(Fight.CHAPTERS).map(Number).filter(n => n <= Fight.part).pop(), cap = `${Fight.part > Fight.HUND ? 'Six duels' : Fight.part === Fight.HUND ? `Number ${Fight.battle?.killed || 1} of a hundred` : Fight.part < 0 ? 'The fight' : Fight.CHAPTERS[at]?.[2] || ''}, ${clockOf(Fight.clock)}`;
  s.toBlob(b => { reelBusy = false; if (!b) return; reel.push({ url:URL.createObjectURL(b), cap }); if (reel.length > MOST) for (let i = 1; i < reel.length-6; i++) URL.revokeObjectURL(reel.splice(i,1)[0].url); /* thinned out evenly, the newest stay */ },'image/jpeg',.84);
}
const clearReel = () => { for (const q of reel.splice(0)) URL.revokeObjectURL(q.url); showReel(false); };
function showReel(on) {
  const box = $('reel'); box.replaceChildren(); box.hidden = !on || !reel.length; if (box.hidden) return; const n = Math.min(6,reel.length), pick = Array.from({ length:n },(_,i) => reel[Math.round(n > 1 ? i*(reel.length-1)/(n-1) : 0)]);
  for (const q of pick) { const b = document.createElement('button'), i = new Image(); i.src = q.url; i.alt = ''; b.setAttribute('aria-label',`Still: ${q.cap}`); b.append(i); b.onclick = () => { const s = $('still'); s.replaceChildren(); const big = new Image(), c = document.createElement('p'); big.src = q.url; big.alt = q.cap; c.textContent = q.cap; s.append(big,c); s.hidden = false; s.onclick = () => { s.hidden = true; b.focus(); }; s.focus(); }; box.append(b); }
}
