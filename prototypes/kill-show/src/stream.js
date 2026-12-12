/* PROTOTYPE - NOT FOR PRODUCTION */
'use strict';
// ---------- set streaming (CFG.stream) ----------
// All nine sets are built when the game loads, but only the ones near the player are drawn: the set you are in, the set behind you
// until its door shuts, and the next set once it has been brought in. The next set is brought in during the Wheel of Fate segment
// (or when a door opens), a batch of pieces a frame, and its shaders are prepared while it is still behind the closed door, so
// walking through is seamless. Every static piece is filed under the set its middle lies in (corridors split at their midpoint);
// lights, particle pools, moving pieces (the jumbotron, the drone) and anything added later are never hidden. Raycasts ignore the
// render layer only for the camera's own picking; bullets and line of sight are cast in the set you are in, which is always drawn.
const STREAM = { by: null, shown: new Set(), queue: [], warm: false };
function streamIndex() { // file every static top-level piece under its set
  const by = rooms.map(() => []), skip = new Set([typeof jumbo !== 'undefined' && jumbo, typeof drone !== 'undefined' && drone]), box = new T.Box3(), c = new T.Vector3(), sz = new T.Vector3();
  for (const o of scene.children) { if (skip.has(o) || o.isLight || o.isCamera || o.isPoints || o.frustumCulled === false || (o.isInstancedMesh && !o.count)) continue;
    box.setFromObject(o); if (box.isEmpty()) continue; box.getCenter(c); box.getSize(sz); if (Math.max(sz.x, sz.z) > CFG.gap * 0.9) continue; // spans sets: keep
    const r = roomAt(c.x, c.z); if (r) by[r.id].push(o); }
  STREAM.by = by; for (const r of rooms) STREAM.shown.add(r.id); if (CFG.stream.batch) for (const r of rooms) batchSet(r, by[r.id]); }
function streamWant() { // the sets that should be drawn now
  const here = roomAt(player.pos.x, player.pos.z), w = new Set(); if (here) w.add(here.id); if (active) w.add(active.id);
  if (STREAM.prev != null && here && STREAM.prev !== here.id && !(active && active.id === here.id && gt - STREAM.enterT > CFG.stream.forgetAfter)) w.add(STREAM.prev); // the set behind you, until you are well into the new one
  if (STREAM.next != null) w.add(STREAM.next); return w; }
// a hidden piece is moved to render layer 1, which the camera does not draw; its own visible flag is left alone (door signs, hidden colliders)
const streamLayer = (o, l) => o.traverse((c) => c.layers.set(l === 0 && BATCH.gone.has(c) ? 2 : l)); // a piece folded into a batch stays undrawn (layer 2)
function streamShow(id, on) { if (STREAM.shown.has(id) === on) return; on ? STREAM.shown.add(id) : STREAM.shown.delete(id); if (on) { STREAM.queue.push(...STREAM.by[id]); STREAM.warm = true; } else { STREAM.queue = STREAM.queue.filter((o) => !STREAM.by[id].includes(o)); for (const o of STREAM.by[id]) streamLayer(o, 1); } }
function streamNext() { const nxt = RUN[clearedN]; if (nxt !== undefined) STREAM.next = nxt; } // bring the next set in (the Wheel segment, or a door opening)
function updateStream() {
  if (!CFG.stream.on) return; if (!STREAM.by) { streamIndex(); }
  const here = roomAt(player.pos.x, player.pos.z); if (here && here.id !== STREAM.here) { STREAM.prev = STREAM.here; STREAM.here = here.id; STREAM.enterT = gt; if (STREAM.next === here.id) STREAM.next = null; }
  const want = streamWant(); for (const r of rooms) streamShow(r.id, want.has(r.id));
  for (let k = 0; k < CFG.stream.perFrame && STREAM.queue.length; k++) streamLayer(STREAM.queue.shift(), 0); // a batch of pieces a frame
  if (CFG.stream.batch) updateBatch(lastDt || 0.016);
  if (!STREAM.queue.length && STREAM.warm) { STREAM.warm = false; scene.remove(FXK.root); renderer.compile(scene, camera); scene.add(FXK.root); } // shaders ready before the door opens (the FX kit's volumes carry a material but no geometry, so they stay out of it)
}

// ---------- batching: a set's repeated static pieces drawn in one go ----------
// Pieces of a set that share a material (speakers, crates, pillars, cable runs, trim) are copied into one merged mesh per material; the
// originals stay in the scene, undrawn (layer 2), so anything that reads them still works. Interactive and moving pieces are left out:
// colliders, doors and their signs, hatches, pop-up barriers, lockers, keys, pickups, shader and see-through pieces. As a safety net,
// the originals are watched once a second: if one is moved or hidden, its batch is undone and the originals are drawn again.
const BATCH = { gone: new WeakSet(), list: [], t: 0 };
function batchSkip() { const s = new Set(); const add = (o) => o && o.traverse && o.traverse((c) => s.add(c));
  for (const m of wallMeshes) add(m); for (const p of pickups) add(p.m);
  for (const r of rooms) { for (const b of r.barriers || []) add(b.mesh); for (const d of r.doors || []) { add(d.mesh); add(d.sign); } for (const h of r.hatches || []) { add(h.panel); add(h.lamp); } }
  for (const L of WONDER.lockers) { add(L.L); add(L.hinge); } for (const k of WONDER.keys3d) add(k.s); return s; }
function batchSet(r, tops) {
  const skip = BATCH.skipSet || (BATCH.skipSet = batchSkip()), groups = new Map();
  for (const o of tops) o.traverse((c) => { if (!c.isMesh || c.isInstancedMesh || c.isSkinnedMesh || skip.has(c) || Array.isArray(c.material) || c.material.isShaderMaterial || c.material.transparent || !c.geometry.index) return;
    for (let a = c; a; a = a.parent) if (!a.visible) return;
    const g = c.geometry, k = c.material.uuid + '|' + Object.keys(g.attributes).sort().join() + '|' + Object.keys(g.morphAttributes).length; if (!groups.has(k)) groups.set(k, []); groups.get(k).push(c); });
  for (const ms of groups.values()) { if (ms.length < CFG.stream.batchMin) continue;
    const names = Object.keys(ms[0].geometry.attributes); let nv = 0, ni = 0; for (const m of ms) { m.updateMatrixWorld(true); nv += m.geometry.attributes.position.count; ni += m.geometry.index.count; }
    const out = {}; for (const n of names) out[n] = new Float32Array(nv * ms[0].geometry.attributes[n].itemSize); const idx = new Uint32Array(ni), v = new T.Vector3(), nm = new T.Matrix3(); let vo = 0, io = 0;
    for (const m of ms) { const g = m.geometry, cnt = g.attributes.position.count; nm.getNormalMatrix(m.matrixWorld);
      for (const n of names) { const A = g.attributes[n], s = A.itemSize, O = out[n];
        for (let i = 0; i < cnt; i++) { if (n === 'position') { v.fromBufferAttribute(A, i).applyMatrix4(m.matrixWorld); O[(vo + i) * 3] = v.x; O[(vo + i) * 3 + 1] = v.y; O[(vo + i) * 3 + 2] = v.z; }
          else if (n === 'normal') { v.fromBufferAttribute(A, i).applyMatrix3(nm).normalize(); O[(vo + i) * 3] = v.x; O[(vo + i) * 3 + 1] = v.y; O[(vo + i) * 3 + 2] = v.z; }
          else for (let j = 0; j < s; j++) O[(vo + i) * s + j] = A.array[i * s + j]; } } /* other attributes (uv, colour) are copied as they are; assumes tightly packed arrays */
      const I = g.index.array; for (let i = 0; i < I.length; i++) idx[io + i] = I[i] + vo; vo += cnt; io += I.length; }
    const geo = new T.BufferGeometry(); for (const n of names) geo.setAttribute(n, new T.BufferAttribute(out[n], ms[0].geometry.attributes[n].itemSize)); geo.setIndex(new T.BufferAttribute(idx, 1)); geo.computeBoundingSphere();
    const mesh = new T.Mesh(geo, ms[0].material); mesh.matrixAutoUpdate = false; mesh.castShadow = ms[0].castShadow; mesh.receiveShadow = ms[0].receiveShadow; mesh.renderOrder = ms[0].renderOrder; scene.add(mesh); STREAM.by[r.id].push(mesh);
    for (const m of ms) { BATCH.gone.add(m); m.layers.set(2); } BATCH.list.push({ mesh, ms, key: ms.map((m) => m.matrixWorld.elements.join()) }); }
}
function updateBatch(dt) { if ((BATCH.t += dt) < 1) return; BATCH.t = 0; // the safety net
  for (const b of BATCH.list) { if (!b.mesh.parent) continue; let bad = false;
    for (let i = 0; i < b.ms.length && !bad; i++) { const m = b.ms[i]; if (!m.parent || m.matrixWorld.elements.join() !== b.key[i]) bad = true; else for (let a = m; a; a = a.parent) if (!a.visible) { bad = true; break; } }
    if (!bad) continue; const lay = b.mesh.layers.mask === 1 ? 0 : 1; scene.remove(b.mesh); b.mesh.geometry.dispose(); for (const m of b.ms) { BATCH.gone.delete(m); m.layers.set(lay); } }
}
