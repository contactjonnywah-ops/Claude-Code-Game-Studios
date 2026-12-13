// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does the starting point feel good: waking on your plot, felling a tree, cutting logs and snapping up a wall and a hearth before the first rain comes in?
// Date: 2026-12-13
'use strict';
//
// The tree and the axe.
// The tree is one wood solid whose grain runs up: a tapered trunk of stacked pieces, branches bonded
// to its sides, and leafy clusters at their tips. It stands on its roots: the solid is fixed to the
// floor for as long as some part of it still touches the ground, and whatever comes loose from that
// part is a free body that falls.
// The axe cuts a slot in the plane of its swing: as long as the blade along its edge, as wide as the
// blade, and as deep as the swing's energy reaches against the wood's toughness, which is far higher
// across the grain than along it. The wood in the slot flies out as chips. A trunk cut most of the way
// through snaps when what is left can no longer carry the weight above it.

// ---- Building the tree ------------------------------------------------------------------------------
/** A convex frustum along dir from c0: radius ra at the start, rb at the end, with sides faces; caps of kinds k0, k1. */
function limbPoly(c0, dir, len, ra, rb, sides, k0, k1, phase) {
  const c1 = [c0[0] + dir[0] * len, c0[1] + dir[1] * len, c0[2] + dir[2] * len];
  const h = len / 2 + Math.max(ra, rb) * 1.5;
  let poly = Frac.box(h, h, h, (c0[0] + c1[0]) / 2, (c0[1] + c1[1]) / 2, (c0[2] + c1[2]) / 2);
  // two axes square to dir
  const a = Math.abs(dir[1]) < 0.9 ? [0, 1, 0] : [1, 0, 0];
  let p = Frac.cross(dir, a); const pl = Frac.len(p); p = [p[0] / pl, p[1] / pl, p[2] / pl];
  const q = Frac.cross(dir, p);
  const slope = (ra - rb) / len;
  for (let i = 0; i < sides; i++) {
    const t = phase + i / sides * Math.PI * 2, u = [p[0] * Math.cos(t) + q[0] * Math.sin(t), p[1] * Math.cos(t) + q[1] * Math.sin(t), p[2] * Math.cos(t) + q[2] * Math.sin(t)];
    let n = [u[0] + dir[0] * slope, u[1] + dir[1] * slope, u[2] + dir[2] * slope]; const nl = Frac.len(n); n = [n[0] / nl, n[1] / nl, n[2] / nl];
    const on = [c0[0] + u[0] * ra, c0[1] + u[1] * ra, c0[2] + u[2] * ra];
    poly = Frac.clip(poly, n, Frac.dot(n, on), 0, '');
  }
  poly = Frac.clip(poly, dir, Frac.dot(dir, c1), k1, '');
  poly = Frac.clip(poly, [-dir[0], -dir[1], -dir[2]], -Frac.dot(dir, c0), k0, '');
  return poly;
}
/** Bonds between pieces that share a face: one plane, facing each other, overlapping. */
function bondTouching(pieces) {
  const out = [];
  for (let i = 0; i < pieces.length; i++) for (let j = i + 1; j < pieces.length; j++) {
    const A = pieces[i], B = pieces[j];
    let apart = false; for (let k = 0; k < 3; k++) if (A.bounds.lo[k] > B.bounds.hi[k] + 1e-4 || B.bounds.lo[k] > A.bounds.hi[k] + 1e-4) apart = true;
    if (apart) continue;
    for (const fa of A.poly.f) for (const fb of B.poly.f) {
      if (Frac.dot(fa.n, fb.n) > -0.9999 || Math.abs(fa.d + fb.d) > 1e-5) continue;
      const ov = Frac.overlap(fa.v, fb.v, fa.n);
      if (ov.area > 1e-6) out.push({ a: A, b: B, n: fa.n, d: fa.d, v: ov.v, area: ov.area, part: true });
    }
  }
  return out;
}
/**
 * A tree standing at (x, z): a fixed wood solid, grain up. The trunk tapers from a flared root to
 * the crown in stacked pieces; branches leave its sides in a spiral, each in two pieces that bend up,
 * with a leafy cluster at the tip and one on the top of the trunk.
 */
let branchIds = 1;
function buildTree(x, z, o = {}) { // o: { H, R, branches } for this tree, else the tuned values
  const H = o.H || tune.treeHeight, R = o.R || tune.treeRadius, sides = 10;
  const lean = rng() * Math.PI * 2, tilt = 0.035; // a slight lean, as trees have
  const up = [Math.sin(lean) * tilt, Math.cos(tilt), Math.cos(lean) * tilt];
  const b = newBody('wood', [0, 1, 0], [x, typeof GROUND === 'number' ? GROUND : 0, z], { x: 0, y: 0, z: 0, w: 1 }, true); // on the ground's top
  b.rooted = true; b.rootY = 0.03; b.tree = true;
  // trunk: a short flared root, then segments up to the crown
  const cuts = [-0.06, 0.3];
  for (let y = 0.3 + 0.55; y < H - 0.2; y += 0.55) cuts.push(y);
  cuts.push(H);
  const radius = y => y < 0.3 ? R * (1.55 - 0.45 * Math.max(0, y) / 0.3) : R * (1.1 - 0.82 * (y - 0.3) / (H - 0.3));
  const phase = rng() * 6.283, trunk = [];
  for (let i = 0; i + 1 < cuts.length; i++) {
    const y0 = cuts[i], y1 = cuts[i + 1];
    const c0 = [up[0] * y0, up[1] * y0, up[2] * y0];
    const piece = makePiece(limbPoly(c0, up, y1 - y0, radius(y0), radius(y1), sides, i === 0 ? 0 : 1, i + 2 === cuts.length ? 0 : 1, phase));
    piece.seg = { y0, y1 }; trunk.push(piece);
  }
  const pieces = trunk.slice();
  const tipLeaf = (piece, c, r) => { piece.leaf = { c, r, seed: Math.floor(rng() * 1e9) }; };
  tipLeaf(trunk[trunk.length - 1], [up[0] * (H + 0.25), up[1] * (H + 0.25), up[2] * (H + 0.25)], tune.treeLeafRadius * 1.3);
  // branches: a spiral up the upper trunk, on a face of the segment they leave from
  const nb = o.branches ?? tune.treeBranches, yLo = H * 0.42, yHi = H * 0.86;
  for (let k = 0; k < nb; k++) {
    const yb = yLo + (yHi - yLo) * (nb > 1 ? k / (nb - 1) : 0.5);
    const seg = trunk.find(p => yb > p.seg.y0 + 0.14 && yb < p.seg.y1 - 0.14) || trunk.find(p => yb >= p.seg.y0 && yb < p.seg.y1);
    if (!seg) continue;
    const yc = (seg.seg.y0 + seg.seg.y1) / 2 + (rng() - 0.5) * 0.1;
    // the face nearest the spiral's direction
    const want = k * 2.39996 + rng() * 0.4;
    let best = null, bd = -2;
    for (const f of seg.poly.f) { if (Math.abs(f.n[1]) > 0.5) continue; const dd = f.n[0] * Math.sin(want) + f.n[2] * Math.cos(want); if (dd > bd) { bd = dd; best = f; } }
    if (!best) continue;
    const fn = best.n, hz = Math.hypot(fn[0], fn[2]), u = [fn[0] / hz, 0, fn[2] / hz];
    // the face's centre line at height yc
    const r0 = (seg.seg.y1 - yc) / (seg.seg.y1 - seg.seg.y0) * radius(seg.seg.y0) + (yc - seg.seg.y0) / (seg.seg.y1 - seg.seg.y0) * radius(seg.seg.y1);
    const cBase = [up[0] * yc + u[0] * r0 * Math.cos(Math.PI / sides), up[1] * yc, up[2] * yc + u[2] * r0 * Math.cos(Math.PI / sides)];
    // put it exactly on the face's plane
    const off = best.d - Frac.dot(fn, cBase); cBase[0] += fn[0] * off; cBase[1] += fn[1] * off; cBase[2] += fn[2] * off;
    const ang = 0.75 + rng() * 0.3, d1 = [u[0] * Math.sin(ang), Math.cos(ang), u[2] * Math.sin(ang)];
    const rb0 = Math.min(r0 * 0.42, 0.055), len1 = 0.55 + rng() * 0.3, len2 = 0.45 + rng() * 0.3;
    const start = [cBase[0] - d1[0] * 0.2, cBase[1] - d1[1] * 0.2, cBase[2] - d1[2] * 0.2];
    let poly = limbPoly(start, d1, len1 + 0.2, rb0, rb0 * 0.7, 7, 1, 1, 0.3);
    poly = Frac.clip(poly, [-fn[0], -fn[1], -fn[2]], -best.d, 1, '');
    if (!poly) continue;
    const L1 = makePiece(poly);
    // a branch remembers where it leaves the trunk: once the tree is down it hangs there on a springy joint (limberUp)
    const bid = branchIds++; L1.branch = bid; L1.limbAt = cBase.slice();
    const c1 = [start[0] + d1[0] * (len1 + 0.2), start[1] + d1[1] * (len1 + 0.2), start[2] + d1[2] * (len1 + 0.2)];
    // the second piece bends up a little and turns a little
    const tw = (rng() - 0.5) * 0.6, s2 = [Math.cos(tw) * u[0] - Math.sin(tw) * u[2], 0, Math.sin(tw) * u[0] + Math.cos(tw) * u[2]];
    let d2 = [s2[0] * Math.sin(ang * 0.7) , Math.cos(ang * 0.7), s2[2] * Math.sin(ang * 0.7)];
    const l2 = Frac.len(d2); d2 = [d2[0] / l2, d2[1] / l2, d2[2] / l2];
    const st2 = [c1[0] - d2[0] * 0.08, c1[1] - d2[1] * 0.08, c1[2] - d2[2] * 0.08];
    let poly2 = limbPoly(st2, d2, len2 + 0.08, rb0 * 0.7, rb0 * 0.3, 7, 1, 0, 0.3);
    poly2 = poly2 && Frac.clip(poly2, [-d1[0], -d1[1], -d1[2]], -Frac.dot(d1, c1), 1, '');
    pieces.push(L1);
    if (poly2) {
      const L2 = makePiece(poly2); L2.branch = bid; pieces.push(L2);
      tipLeaf(L2, [st2[0] + d2[0] * (len2 + 0.2), st2[1] + d2[1] * (len2 + 0.2), st2[2] + d2[2] * (len2 + 0.2)], tune.treeLeafRadius * (0.85 + rng() * 0.3));
    } else tipLeaf(L1, c1, tune.treeLeafRadius);
  }
  b.bonds = bondTouching(pieces);
  for (const p of pieces) { b.pieces.push(p); attachCollider(b, p); }
  updateThreshold(b);
  return b;
}

// ---- Leaves: a soft, light cluster that rides on the piece it grows from -----------------------------
const leafMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.92, metalness: 0, flatShading: true });
/** A cluster of lumpy blobs, built from the cluster's own seed so it looks the same after an undo. */
function leafMesh(leaf) {
  let s = leaf.seed >>> 0; const r01 = () => { s = (s + 0x6D2B79F5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  const g = new THREE.Group(), n = 4;
  for (let i = 0; i < n; i++) {
    const geo = new THREE.IcosahedronGeometry(leaf.r * (i ? 0.55 + r01() * 0.2 : 0.75), 1);
    const pos = geo.attributes.position, col = [];
    for (let j = 0; j < pos.count; j++) {
      const k = 0.82 + r01() * 0.3; pos.setXYZ(j, pos.getX(j) * k, pos.getY(j) * k * 0.85, pos.getZ(j) * k);
      const sh = 0.75 + r01() * 0.35; col.push(0.3 * sh, 0.5 * sh, 0.2 * sh); // mossy green
    }
    geo.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); geo.computeVertexNormals();
    const m = new THREE.Mesh(geo, leafMat); m.castShadow = m.receiveShadow = true;
    if (i) { const a = r01() * 6.283, e = (r01() - 0.3) * 1.2; m.position.set(Math.cos(a) * Math.cos(e) * leaf.r * 0.45, Math.sin(e) * leaf.r * 0.4, Math.sin(a) * Math.cos(e) * leaf.r * 0.45); }
    g.add(m);
  }
  g.position.set(leaf.c[0], leaf.c[1], leaf.c[2]);
  return g;
}
/** The cluster's collider: a light ball in the body's frame, so a fallen crown rests on its leaves. */
function attachLeaf(body, piece) {
  const L = piece.leaf, r = L.r * 0.8;
  const desc = RAPIER.ColliderDesc.ball(r).setTranslation(L.c[0], L.c[1], L.c[2]).setDensity(tune.leafDensity).setFriction(0.9).setRestitution(0.05)
    .setCollisionGroups(0x0002fffd); // leaves pass through leaves: a fallen tree's branches, each its own solid, have crowns that overlap
  piece.leafCol = world.createCollider(desc, body.rb);
  colMap.set(piece.leafCol.handle, { piece, body, leaf: true });
  if (!piece.leafMesh) piece.leafMesh = leafMesh(L);
  body.group.add(piece.leafMesh);
}
function detachLeaf(body, piece) {
  if (piece.leafCol) { colMap.delete(piece.leafCol.handle); world.removeCollider(piece.leafCol, false); piece.leafCol = null; }
  if (piece.leafMesh) body.group.remove(piece.leafMesh);
}
/** When a leafy piece is cut, its cluster stays with the new piece nearest to it. */
function passLeaf(X, frags) {
  if (!X.leaf || !frags.length) return;
  const c = X.leaf.c; let best = null, bd = Infinity;
  for (const p of frags) { const d = Math.hypot(p.c[0] - c[0], p.c[1] - c[1], p.c[2] - c[2]); if (d < bd) { bd = d; best = p; } }
  best.leaf = X.leaf; best.leafMesh = X.leafMesh;
}
/** A rooted solid keeps the group that still touches the ground; with none left, it comes free. */
function rootFirst(b, comps) {
  if (!b.rooted) return;
  const onRoots = c => c.some(p => p.bounds.lo[1] < b.rootY);
  const i = comps.findIndex(onRoots);
  if (i > 0) comps.unshift(comps.splice(i, 1)[0]);
  if (b.boulder) { // stone too heavy to carry stays where it is, sunk in the ground with the rest: a boulder never comes loose whole
    const D = density(b.mat);
    for (let k = comps.length - 1; k >= 1; k--) if (comps[k].reduce((s, q) => s + q.vol, 0) * D > tune.rockHoldMass) comps[0].push(...comps.splice(k, 1)[0]);
    return;
  }
  if (i < 0) { b.rooted = false; b.rb.setBodyType(RAPIER.RigidBodyType.Dynamic, true); }
}
/** Mass and centre of a set of pieces in the body's frame, leaves included. */
function massOf(b, pieces) {
  let m = 0, cx = 0, cy = 0, cz = 0;
  const add = (mm, c) => { m += mm; cx += c[0] * mm; cy += c[1] * mm; cz += c[2] * mm; };
  for (const p of pieces) { add(p.vol * density(b.mat), p.c); if (p.leaf) add(4 / 3 * Math.PI * (p.leaf.r * 0.8) ** 3 * tune.leafDensity, p.leaf.c); }
  return { m, c: m > 0 ? [cx / m, cy / m, cz / m] : [0, 0, 0] };
}

// ---- The axe ------------------------------------------------------------------------------------------
/**
 * The plane of a swing at angle deg on screen (0 across, 90 straight down), for a view along d:
 * the swing's plane holds the view's level forward direction and the edge's tilt. The blade bites
 * along m (the view, laid into that plane), its edge runs along e, and N is square to the cut.
 */
function swingFrame(deg, d) {
  let f = [d[0], 0, d[2]]; const fl = Math.hypot(f[0], f[2]) || 1; f = [f[0] / fl, 0, f[2] / fl];
  const rgt = [-f[2], 0, f[0]], a = deg * Math.PI / 180;
  const e0 = [rgt[0] * Math.cos(a), Math.sin(a), rgt[2] * Math.cos(a)];
  let N = Frac.cross(f, e0); const nl = Frac.len(N); N = [N[0] / nl, N[1] / nl, N[2] / nl];
  const dn = Frac.dot(d, N); let m = [d[0] - N[0] * dn, d[1] - N[1] * dn, d[2] - N[2] * dn];
  const ml = Frac.len(m); m = ml > 0.3 ? [m[0] / ml, m[1] / ml, m[2] / ml] : f;
  const e = Frac.cross(N, m);
  return { N, m, e };
}
/** How deep a swing of energy E bites into body b for a cut square to N (world), and the toughness it meets. */
function biteDepth(b, N, E) {
  const g = b.grain ? qRot(b.rb.rotation(), b.grain) : null, gn = g ? Frac.dot(N, g) : 1;
  const k = b.mat === 'wood' ? tune.axeAlongGrain + (tune.axeAcrossGrain - tune.axeAlongGrain) * gn * gn : tune.axeAcrossGrain;
  const Gc = toughness(b.mat) * k;
  return { D: Math.min(tune.axeMaxDepth, tune.axeCutShare * E / (Gc * tune.axeBladeLength)), Gc, across: Math.abs(gn) };
}
/**
 * One swing into body b at world point P: a slot (axeBladeLength along e, axeBladeWidth across N,
 * as deep as the energy reaches along m) is cut out of every piece it crosses. The pieces around the
 * slot stay bonded where they still touch; the slot's wood is thrown out as chips. A rooted trunk cut
 * across its grain is then checked: if what is left cannot carry what is above it, it snaps.
 */
function chopBody(b, P, fr, E) {
  const L = tune.axeBladeLength, w = tune.axeBladeWidth, bite = biteDepth(b, fr.N, E), D = bite.D;
  const res = { source: 'Axe', mat: b.mat, E, broke: false, made: 0, loose: 0, verts: 0, dust: 0, P, why: '', axe: { L, w, D, Gc: bite.Gc, across: bite.across, chips: 0, hold: null } };
  if (D < tune.axeMinDepth) { res.why = 'glanced'; return res; }
  if (totalPieces() > tune.maxPieces) { res.why = 'limit'; return res; }
  const qi = qInv(b.rb.rotation()), Pl = toLocal(b.rb, P), N = qRot(qi, fr.N), m = qRot(qi, fr.m), e = qRot(qi, fr.e);
  const front = Math.min(0.3, L);
  const planes = [[N, Frac.dot(N, Pl) + w / 2], [[-N[0], -N[1], -N[2]], -Frac.dot(N, Pl) + w / 2], [e, Frac.dot(e, Pl) + L / 2], [[-e[0], -e[1], -e[2]], -Frac.dot(e, Pl) + L / 2], [m, Frac.dot(m, Pl) + D], [[-m[0], -m[1], -m[2]], -Frac.dot(m, Pl) + front]];
  // the slot's box, to find the pieces it can reach
  const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity];
  for (const sn of [-1, 1]) for (const se of [-1, 1]) for (const sm of [-front, D]) for (let k = 0; k < 3; k++) {
    const v = Pl[k] + N[k] * sn * w / 2 + e[k] * se * L / 2 + m[k] * sm; lo[k] = Math.min(lo[k], v); hi[k] = Math.max(hi[k], v);
  }
  const near = b.pieces.filter(p => { for (let k = 0; k < 3; k++) if (p.bounds.lo[k] > hi[k] || p.bounds.hi[k] < lo[k]) return false; return true; });
  const cutTag = 'c' + (++cutCount) + ':';
  const keep = new Set(b.pieces), newPieces = [], newBonds = [], chips = [];
  let cut = false;
  for (const X of near) {
    let inner = X.poly; const parts = [];
    for (let k = 0; k < planes.length && inner; k++) {
      const [n, d] = planes[k], out = Frac.clip(inner, [-n[0], -n[1], -n[2]], -d, 1, cutTag + 'a' + k);
      if (out && out !== inner) parts.push(out);
      inner = out === inner ? null : Frac.clip(inner, n, d, 1, cutTag + 'a' + k);
    }
    if (!inner) continue; // the slot missed this piece
    cut = true;
    const frags = [];
    for (const poly of parts) { const p = makePiece(poly); if (p.vol < tune.minPieceVolume) { res.dust += p.vol; continue; } p.cell = false; frags.push(p); }
    // the slot's wood, sliced along the bite into chips
    let s0 = Infinity, s1 = -Infinity;
    for (const f of inner.f) for (const v of f.v) { const s = Frac.dot(m, v); s0 = Math.min(s0, s); s1 = Math.max(s1, s); }
    const nc = Math.max(1, Math.min(8, Math.ceil((s1 - s0) / tune.axeChipLength)));
    let rest = inner;
    for (let i = 1; i <= nc && rest; i++) {
      const cutAt = s0 + (s1 - s0) * i / nc, chip = i < nc ? Frac.clip(rest, m, cutAt, 1, cutTag + 'x' + i) : rest;
      if (chip) { const p = makePiece(chip); if (p.vol < tune.minPieceVolume) res.dust += p.vol; else chips.push(p); res.verts += chip.f.length; }
      rest = i < nc ? Frac.clip(rest, [-m[0], -m[1], -m[2]], -cutAt, 1, cutTag + 'x' + i) : null;
    }
    keep.delete(X); detachCollider(b, X);
    bondFrags(frags, newBonds);
    passBonds(b, X, frags, newBonds);
    passBonds({ bonds: newBonds.slice() }, X, frags, newBonds); // a piece cut earlier in this swing may have bonded to X
    passLeaf(X, frags);
    for (const p of frags) newPieces.push(p);
  }
  if (!cut) { res.why = 'missed'; return res; }
  b.bonds = b.bonds.filter(bd => !bd.dead).concat(newBonds.filter(bd => !bd.dead));
  for (const p of newPieces) keep.add(p);
  b.pieces = [...keep];
  for (const p of newPieces) if (!attachCollider(b, p)) { b.pieces.splice(b.pieces.indexOf(p), 1); res.dust += p.vol; }
  if (overlay) for (const p of newPieces) if (p.col) { p.over = pieceOverlay(p); b.group.add(p.over); }
  // the chips fly back out of the slot
  const tr = b.rb.translation(), rot = b.rb.rotation();
  for (const p of chips) {
    const nb = newBody(b.mat, b.grain, [tr.x, tr.y, tr.z], rot);
    nb.pieces.push(p); if (!attachCollider(nb, p)) { removeBody(nb); res.dust += p.vol; continue; }
    const s = tune.axeChipSpeed * (0.6 + rng() * 0.8);
    nb.rb.setLinvel({ x: -fr.m[0] * s + (rng() - 0.5) * s * 0.6, y: -fr.m[1] * s + s * 0.5, z: -fr.m[2] * s + (rng() - 0.5) * s * 0.6 }, true);
    nb.rb.setAngvel({ x: (rng() - 0.5) * 20, y: (rng() - 0.5) * 20, z: (rng() - 0.5) * 20 }, true);
    nb.lastBreak = stepN; updateThreshold(nb);
  }
  res.made = newPieces.length; res.axe.chips = chips.length;
  // a rooted trunk cut across its grain: can what is left carry what is above?
  if (b.rooted && b.grain && Math.abs(Frac.dot(N, b.grain)) > 0.7) res.axe.hold = holdCheck(b, Pl, N);
  res.loose = splitBody(b, P, fr.m, tune.ejectShare * E * 0.05, L) + chips.length;
  if (res.axe.hold && res.axe.hold.snapped) res.why = 'felled';
  res.broke = true;
  puff(P, Math.min(30, 6 + chips.length * 3), b.mat);
  stats.breaks++; sfx.crack(4 + chips.length, b.mat === 'wood');
  return res;
}
/**
 * The bending check on what is left of a cut trunk. The pieces on the far side of the cut's plane
 * (from the roots) hang on the bonds that cross it. Their weight, with a lever of how far their
 * centre lies off those bonds plus treeSway, bends that section: stress = 6 M / A^1.5 for a section
 * of area A. Past woodBendStrength those bonds break and the far side comes free.
 */
function holdCheck(b, Pl, N) {
  const d0 = Frac.dot(N, Pl), side = c => Frac.dot(N, c) - d0 > 1e-4 ? 1 : -1;
  const rootSide = side([0, b.rootY - 0.5, 0]);
  const far = new Set(b.pieces.filter(p => side(p.c) !== rootSide));
  if (!far.size) return null;
  // the bonds that carry the far side's weight across the cut: those on faces that lie along it
  const cross = b.bonds.filter(bd => far.has(bd.a) !== far.has(bd.b) && Math.abs(Frac.dot(bd.n, N)) > 0.7);
  if (!cross.length) return { area: 0, stress: Infinity, snapped: true }; // cut right through: nothing is left to hold it up, it comes down
  let A = 0, hc = [0, 0, 0];
  for (const bd of cross) { const c = Frac.centroid(bd.v); A += bd.area; for (let k = 0; k < 3; k++) hc[k] += c[k] * bd.area; }
  hc = hc.map(v => v / A);
  const M = massOf(b, [...far]), g = b.grain;
  const r = [M.c[0] - hc[0], M.c[1] - hc[1], M.c[2] - hc[2]], rg = Frac.dot(r, g);
  const lever = Math.hypot(r[0] - g[0] * rg, r[1] - g[1] * rg, r[2] - g[2] * rg) + tune.treeSway;
  const stress = 6 * M.m * tune.gravity * lever / Math.pow(A, 1.5);
  const res = { area: A, mass: M.m, lever, stress, snapped: stress > tune.woodBendStrength };
  if (res.snapped) { const dead = new Set(cross); b.bonds = b.bonds.filter(bd => !dead.has(bd)); }
  return res;
}

// ---- The blade's mark where you aim ------------------------------------------------------------------
let axeGhost = null; // made on first use: the room's scene does not exist yet when this file loads
function hideAxeGhost() { if (axeGhost) axeGhost.visible = false; }
/** Shows the slot a swing would cut where the pointer is: its length, width and depth, in the plane of the swing. */
function showAxeGhost(x, y, deg) {
  if (!axeGhost) {
    axeGhost = new THREE.Mesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ color: 0xd2161e, transparent: true, opacity: 0.35, depthWrite: false, depthTest: false }));
    axeGhost.add(new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.BoxGeometry(1, 1, 1)), new THREE.LineBasicMaterial({ color: 0xd2161e, depthTest: false })));
    axeGhost.renderOrder = 5; scene3.add(axeGhost);
  }
  const a = aimAt(x, y, true);
  axeGhost.visible = false;
  if (!a.P || !a.what || !a.what.body) return;
  const d = [a.d.x, a.d.y, a.d.z], fr = swingFrame(deg, d), D = Math.max(0.005, biteDepth(a.what.body, fr.N, tune.axeEnergy).D);
  const M = new THREE.Matrix4().makeBasis(new THREE.Vector3(...fr.e), new THREE.Vector3(...fr.N), new THREE.Vector3(...fr.m));
  axeGhost.quaternion.setFromRotationMatrix(M);
  axeGhost.scale.set(tune.axeBladeLength, tune.axeBladeWidth, D);
  axeGhost.position.set(a.P[0] + fr.m[0] * D / 2, a.P[1] + fr.m[1] * D / 2, a.P[2] + fr.m[2] * D / 2);
  axeGhost.visible = true;
}
/** The swing's angle from a drag on screen: which way the stroke ran, folded to -90..90 degrees (down is 90). */
function dragAngle(dx, dy) {
  let a = Math.atan2(-dy, dx) * 180 / Math.PI;
  if (a > 90) a -= 180; if (a < -90) a += 180;
  a = Math.round(a / CONFIG.axeAngle.step) * CONFIG.axeAngle.step;
  return a <= -90 ? 90 : a; // up and down are the same swing
}
