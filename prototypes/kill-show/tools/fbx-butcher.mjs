// PROTOTYPE - NOT FOR PRODUCTION
// FBX -> raw arrays (positions, normals, uvs, index) via three's FBXLoader in node
import * as THREE from '../node_modules/three/build/three.module.js';
import { FBXLoader } from '../node_modules/three/examples/jsm/loaders/FBXLoader.js';
import fs from 'fs';
const buf = fs.readFileSync(process.argv[2]); const ab = buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength);
globalThis.self = globalThis; globalThis.window = globalThis; globalThis.document = { createElementNS: () => ({ style: {}, addEventListener() {} }) };
const L = new FBXLoader(); L.manager.setURLModifier(() => 'data:,'); const o = L.parse(ab, '');
const out = []; o.updateMatrixWorld(true);
o.traverse((m) => { if (m.isMesh) { const g = m.geometry.clone(); g.applyMatrix4(m.matrixWorld); const a = (n) => g.getAttribute(n);
  out.push({ name: m.name, skinned: !!m.isSkinnedMesh, n: a('position').count, idx: g.index ? g.index.count : 0, groups: g.groups.length, pos: Array.from(a('position').array), nrm: a('normal') ? Array.from(a('normal').array) : null, uv: a('uv') ? Array.from(a('uv').array) : null, ix: g.index ? Array.from(g.index.array) : null }); } });
let bones = 0; o.traverse((m) => { if (m.isBone) bones++; });
console.log(out.map((m) => [m.name, m.skinned, m.n, m.idx, m.groups]), 'bones', bones, 'anims', (o.animations || []).length);
fs.writeFileSync(process.argv[3], JSON.stringify(out));
