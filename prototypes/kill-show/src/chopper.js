/* PROTOTYPE - NOT FOR PRODUCTION */
// Big Chopper, the Bake-Off champion (assets/chopper.js): builds his skinned body and his flamethrower and animates them together.
// The gun rides his chest bone, so turning or tilting the torso aims it; every frame each arm is bent (two-bone IK) so its hand
// stays on the gun's grip, and each hand is turned along the gun. Modes: 'idle', 'fire' (turns and tilts to aim at a point),
// 'sweep' (turns round and round while firing), 'emerge' (rises up, arms high, then settles), 'die' (topples backwards).
// makeChopper(scale) -> { root, set(mode), aimAt(Vector3 | null), update(dt), muzzle(out), forward(out), firing }.
'use strict';
function makeChopper(scale = 1, opts = {}) {
  const T = THREE, D = window.AI_CHOPPER; if (!D) return null;
  const C = Object.assign({ unlit: false, sink: false, turn: 2.6, sweep: 1.4, rise: 1.4, die: 1.1, recoil: 0.012, pitchMax: 0.9 }, opts); // turn and sweep in rad/s, rise and die in s
  const b64 = (x, A) => new A(Uint8Array.from(atob(x), (c) => c.charCodeAt(0)).buffer);
  const tex = retroTex(D.tex);
  const mat = retroMat(opts.unlit ? new T.MeshBasicMaterial({ map: tex, color: 0xe0dcd8 }) : new T.MeshLambertMaterial({ map: tex })); // unlit in the game, where the set's centre light sits right beside him
  const geo = (G, skin) => { const g = new T.BufferGeometry(); g.setAttribute('position', new T.BufferAttribute(b64(G.pos, Float32Array), 3)); g.setAttribute('normal', new T.BufferAttribute(b64(G.nrm, Float32Array), 3));
    g.setAttribute('uv', new T.BufferAttribute(b64(G.uv, Float32Array), 2)); g.setIndex(new T.BufferAttribute(b64(G.idx, Uint16Array), 1));
    if (skin) { g.setAttribute('skinIndex', new T.Uint16BufferAttribute(b64(G.si, Uint16Array), 4)); g.setAttribute('skinWeight', new T.Float32BufferAttribute(b64(G.sw, Float32Array), 4)); }
    g.computeBoundingSphere(); return g; };
  // skeleton from the rest (T-pose) head positions
  const bones = D.bones.map(([n]) => Object.assign(new T.Bone(), { name: n })), B = {};
  D.bones.forEach(([n, p, h], i) => { const ph = p >= 0 ? D.bones[p][2] : [0, 0, 0]; bones[i].position.set(h[0] - ph[0], h[1] - ph[1], h[2] - ph[2]); if (p >= 0) bones[p].add(bones[i]); B[n] = bones[i]; });
  const root = new T.Group(), pivot = new T.Group(), body = new T.SkinnedMesh(geo(D.body, true), mat);
  root.add(pivot); pivot.add(body); body.add(bones[0]); body.frustumCulled = false; root.scale.setScalar(scale);
  root.updateMatrixWorld(true); body.bind(new T.Skeleton(bones));
  const gun = new T.Mesh(geo(D.gun), mat), mount = new T.Group(); mount.position.fromArray(D.gun.mount); B.chest.add(mount); mount.add(gun);
  const grip = { L: new T.Vector3().fromArray(D.gun.grip.L), R: new T.Vector3().fromArray(D.gun.grip.R) }, muzzleL = new T.Vector3().fromArray(D.gun.muzzle);
  // two-bone IK: bend upper arm and forearm so the wrist reaches the target, elbow toward the pole
  const _a = new T.Vector3(), _b = new T.Vector3(), _c = new T.Vector3(), _q = new T.Quaternion(), REST = {};
  for (const b of bones) REST[b.name] = b.position.clone();
  function point(bone, childRest, worldTarget) { bone.parent.updateMatrixWorld(true); bone.parent.getWorldQuaternion(_q).invert(); const from = bone.getWorldPosition(_a);
    bone.quaternion.setFromUnitVectors(_c.copy(childRest).normalize(), _b.copy(worldTarget).sub(from).applyQuaternion(_q).normalize()); bone.updateMatrixWorld(true); }
  function reach(side, target, pole) {
    const up = B['upper.' + side], fo = B['fore.' + side], ha = B['hand.' + side], S = up.getWorldPosition(new T.Vector3()), s = up.getWorldScale(_c).x;
    const la = REST['fore.' + side].length() * s, lb = REST['hand.' + side].length() * s, tv = target.clone().sub(S), d = Math.min(Math.max(tv.length(), 1e-4), (la + lb) * 0.999), n = tv.normalize();
    const ca = (la * la + d * d - lb * lb) / (2 * la * d), sa = Math.sqrt(Math.max(0, 1 - ca * ca)), m = pole.clone().sub(n.clone().multiplyScalar(pole.dot(n))).normalize();
    point(up, REST['fore.' + side], S.clone().addScaledVector(n, la * ca).addScaledVector(m, la * sa)); point(fo, REST['hand.' + side], S.clone().addScaledVector(n, d));
    const fwd = gun.getWorldDirection(new T.Vector3()); ha.parent.getWorldQuaternion(_q).invert(); ha.quaternion.setFromUnitVectors(new T.Vector3(side === 'L' ? 1 : -1, 0, 0), fwd.applyQuaternion(_q).normalize()); // the hand lies along the gun
  }
  const st = { mode: 'idle', t: 0, mt: 0, target: null, yaw: 0, pitch: 0.25, spin: 0 }, wrap = (a) => Math.atan2(Math.sin(a), Math.cos(a));
  const api = { root, gun, bones: B, firing: false,
    opts: C, set(mode) { if (st.mode === 'die' && mode !== 'emerge') return; st.mode = mode; st.mt = 0; if (mode === 'sweep') st.spin = st.yaw; },
    aimAt(v) { st.target = v ? v.clone() : null; },
    muzzle(out = new T.Vector3()) { return gun.localToWorld(out.copy(muzzleL)); },
    forward(out = new T.Vector3()) { return gun.getWorldDirection(out); },
    update(dt) {
      st.t += dt; st.mt += dt; const t = st.t, m = st.mode;
      for (const b of bones) if (!/^(upper|fore|hand)/.test(b.name)) b.quaternion.identity(); // torso and legs posed fresh each frame; arms come from IK
      // where to aim: the target's bearing and drop from the gun's height
      let yawT = st.yaw, pitchT = 0.25;
      if (st.target) { root.updateMatrixWorld(true); const o = B.chest.getWorldPosition(_a), dx = st.target.x - o.x, dz = st.target.z - o.z; yawT = Math.atan2(dx, dz); pitchT = Math.min(C.pitchMax, Math.max(-0.4, Math.atan2(o.y - st.target.y, Math.hypot(dx, dz)))); }
      if (m === 'sweep') { st.spin += C.sweep * dt; st.yaw = st.spin; pitchT = st.target ? pitchT : 0.35; }
      else if (m === 'fire' || m === 'idle') { const dy = wrap(yawT - st.yaw); st.yaw += Math.sign(dy) * Math.min(Math.abs(dy), C.turn * dt * (m === 'idle' ? 0.4 : 1)); if (m === 'idle') pitchT = 0.3; }
      st.pitch += (pitchT - st.pitch) * Math.min(1, dt * 6);
      root.rotation.y = st.yaw; api.firing = m === 'fire' || m === 'sweep';
      // torso: breathing, the aim tilt split over spine and chest, recoil shake while firing, a shuffle of the feet while turning
      const br = Math.sin(t * 2.2) * 0.025, rc = api.firing ? (Math.random() - 0.5) * C.recoil * 8 : 0;
      B.spine.rotation.set(st.pitch * 0.4 + br, 0, 0); B.chest.rotation.set(st.pitch * 0.6 - br * 0.5 + rc, rc * 0.6, 0);
      B.neck.rotation.set(-st.pitch * 0.5, 0, 0); B.head.rotation.set(Math.sin(t * 1.3) * 0.05, m === 'idle' ? Math.sin(t * 0.7) * 0.3 : 0, 0);
      const step = m === 'sweep' ? Math.sin(t * 9) * 0.25 : 0; B['thigh.L'].rotation.x = step; B['thigh.R'].rotation.x = -step; B['shin.L'].rotation.x = Math.max(0, -step) * 1.4; B['shin.R'].rotation.x = Math.max(0, step) * 1.4;
      mount.position.fromArray(D.gun.mount); if (api.firing) mount.position.z -= Math.random() * C.recoil; // the gun kicks back
      // emerge: rises from below with the gun held high, then settles; die: topples backwards
      if (m === 'emerge') { const k = Math.min(1, st.mt / C.rise), e = 1 - (1 - k) ** 3; pivot.position.y = (e - 1) * 1.1; const up = (1 - k) * 0.9 + Math.sin(k * Math.PI) * 0.5; B.chest.rotation.x -= up; B.spine.rotation.x -= Math.sin(k * Math.PI) * 0.3; B.neck.rotation.x += up * 0.8; if (k >= 1) api.set('idle'); }
      else if (m !== 'die') pivot.position.y = 0;
      if (m === 'die' && C.sink) { const k = Math.min(1, st.mt / (C.die * 1.6)); pivot.position.y = -k * k * 1.1; pivot.rotation.x = -k * 0.35; B.chest.rotation.x -= k * 0.6; B.head.rotation.x -= k * 0.4; } // set in something (a cake): sinks back down into it
      else if (m === 'die') { const k = Math.min(1, st.mt / C.die); pivot.rotation.x = -(k * k) * Math.PI / 2; pivot.position.z = -k * 0.15;
        for (const b of bones) if (/^(spine|chest|neck|thigh|shin)/.test(b.name)) b.rotation.set(0, 0, 0); B.head.rotation.set(0, 0.4 * k, 0); } /* flat on his back */ else { pivot.rotation.x = 0; pivot.position.z = 0; }
      root.updateMatrixWorld(true);
      // both hands onto the gun: right on the rear grip, left on the fore grip; elbows out and down
      const side = (sx) => new T.Vector3(sx, -1, -0.6).applyQuaternion(root.getWorldQuaternion(new T.Quaternion())).normalize();
      if (m === 'die' && !C.sink) { for (const b of bones) if (/^(upper|fore|hand)/.test(b.name)) b.quaternion.identity(); return; } // he has let go: arms flung out
      reach('R', gun.localToWorld(grip.R.clone()), side(-1)); reach('L', gun.localToWorld(grip.L.clone()), side(1));
    } };
  api.update(0); return api;
}
