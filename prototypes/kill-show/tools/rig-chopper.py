# PROTOTYPE - NOT FOR PRODUCTION
# Big Chopper: split the flamethrower from the body, build a skeleton for the T-posed body and skin it (bone weights by distance to each
# bone, with region gates so arms, legs, torso and the apron do not pull on each other), then write assets/chopper.js.
import sys, io, json, base64, numpy as np
from PIL import Image
# usage: python3 tools/rig-chopper.py <the Meshy Butcher Boar Chef GLB>   (writes assets/chopper.js next to this folder)
import os, struct
def load(path):  # one mesh, one primitive, base-colour texture (Meshy export)
    f = open(path, 'rb').read(); l = struct.unpack('<I', f[12:16])[0]; j = json.loads(f[20:20 + l]); b = f[20 + l + 8:]
    def acc(i):
        a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]; o = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a['componentType']]
        return np.frombuffer(b, dt, a['count'] * n, o).reshape(a['count'], n) if n > 1 else np.frombuffer(b, dt, a['count'], o)
    P = j['meshes'][0]['primitives'][0]; at = P['attributes']; tex = j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']; bv = j['bufferViews'][j['images'][j['textures'][tex]['source']]['bufferView']]
    img = Image.open(io.BytesIO(b[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']])).convert('RGB')
    return acc(at['POSITION']).astype(np.float32), acc(at['NORMAL']).astype(np.float32), acc(at['TEXCOORD_0']).astype(np.float32), acc(P['indices']).astype(np.uint32), img
pos, nrm, uv, idx, img = load(sys.argv[1])
# the flamethrower stands apart on the floor by his left foot: the welded pieces wholly left of x 0.25 and below the waist
key = np.round(pos / 1e-4).astype(np.int64); _, wid = np.unique(key, axis=0, return_inverse=True); wid = wid.ravel(); par = np.arange(wid.max() + 1)
def find(a):
    while par[a] != a: par[a] = par[par[a]]; a = par[a]
    return a
for a, b, c in wid[idx.reshape(-1, 3)]: ra = find(a); par[find(b)] = ra; par[find(c)] = ra
comp = np.array([find(w) for w in wid]); W = np.zeros(len(pos), bool)
for l in np.unique(comp):
    m = comp == l
    if pos[m][:, 0].min() > 0.25 and pos[m][:, 1].max() < 0.0: W |= m
# bones: name, parent, head position (rest = the model's T-pose); the character faces +z, its left is +x
B = [('hips', -1, (0, -0.06, 0)), ('spine', 0, (0, 0.03, -0.01)), ('chest', 1, (0, 0.13, -0.03)), ('neck', 2, (0, 0.21, -0.03)), ('head', 3, (0, 0.27, -0.02))]
for s, n in ((1, 'L'), (-1, 'R')):
    c = len(B); B += [('clav.' + n, 2, (s * 0.1, 0.16, -0.05)), ('upper.' + n, c, (s * 0.2, 0.15, -0.05)), ('fore.' + n, c + 1, (s * 0.33, 0.11, -0.03)), ('hand.' + n, c + 2, (s * 0.42, 0.09, -0.01))]
for s, n in ((1, 'L'), (-1, 'R')):
    c = len(B); B += [('thigh.' + n, 0, (s * 0.1, -0.08, 0)), ('shin.' + n, c, (s * 0.1, -0.27, 0)), ('foot.' + n, c + 1, (s * 0.13, -0.41, 0))]
NB = len(B); H = np.array([b[2] for b in B], float); names = [b[0] for b in B]; ix = {n: i for i, n in enumerate(names)}
END = {'head': (0, 0.48, -0.02), 'hand.L': (0.5, 0.08, 0), 'hand.R': (-0.5, 0.08, 0), 'foot.L': (0.15, -0.47, 0.12), 'foot.R': (-0.15, -0.47, 0.12)}
tail = np.zeros((NB, 3))
for i, (n, p, h) in enumerate(B):
    kids = [j for j, b in enumerate(B) if b[1] == i and not b[0].startswith('clav') and not b[0].startswith('thigh')]
    tail[i] = END[n] if n in END else (H[kids[0]] if kids else H[i] + (0, 0.05, 0))
def segdist(P, a, b):
    ab = b - a; t = np.clip(((P - a) @ ab) / max(1e-9, ab @ ab), 0, 1); return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)
P = pos[~W]; D = np.stack([segdist(P, H[i], tail[i]) for i in range(NB)], 1)
x, y, z = P[:, 0], P[:, 1], P[:, 2]; side = np.where(x >= 0, 'L', 'R')
pen = np.full_like(D, 5.0)  # bones outside a vertex's region count as much further away
arm = np.abs(x) > 0.19; leg = (y < -0.1) & ~((z > 0.06) & (y > -0.32)); head = y > 0.2
for k, n in enumerate(names):
    if n in ('hips', 'spine', 'chest'): pen[~arm & ~head & ~leg | (np.abs(x) < 0.24) & ~leg, k] = 1
    if n in ('neck', 'head'): pen[head & ~arm, k] = 1
    if n.startswith('clav'): pen[(side == n[-1]) & (y > 0.0) & (np.abs(x) < 0.27), k] = 1
    if n.split('.')[0] in ('upper', 'fore', 'hand'): pen[arm & (side == n[-1]), k] = 1
    if n.split('.')[0] in ('thigh', 'shin', 'foot'): pen[leg & (side == n[-1]), k] = 1
    if n == 'hips': pen[leg, k] = 1
Dp = D * pen; order = np.argsort(Dp, 1)[:, :4]; d4 = np.take_along_axis(Dp, order, 1)
w = 1 / (d4 + 0.012) ** 4; w /= w.sum(1, keepdims=True); w[w < 0.02] = 0; w /= w.sum(1, keepdims=True)
# the body mesh (weapon triangles dropped) and the weapon mesh, each re-indexed
def sub(mask):
    keep = np.where(mask)[0]; remap = -np.ones(len(pos), np.int64); remap[keep] = np.arange(len(keep)); t = idx.reshape(-1, 3); t = t[mask[t].all(1)]; return keep, remap[t].ravel()
bk, bi = sub(~W); gk, gi = sub(W)
e = lambda a: base64.b64encode(np.ascontiguousarray(a).tobytes()).decode()
# weapon: centred, then turned so its top (the nozzle end) points forward along +z; mounted on the chest in front of the belly
gp = pos[gk].copy(); c = (gp.min(0) + gp.max(0)) / 2; gp -= c; gp = np.stack([gp[:, 0], -gp[:, 2], gp[:, 1]], 1); gn = nrm[gk]; gn = np.stack([gn[:, 0], -gn[:, 2], gn[:, 1]], 1)
L = float(gp[:, 2].max() - gp[:, 2].min()); r0 = float(gp[:, 2].min())
out = {'tex': None, 'bones': [[n, p, list(map(float, h))] for n, p, h in B],
  'body': {'pos': e(P.astype(np.float32)), 'nrm': e(nrm[bk].astype(np.float32)), 'uv': e(uv[bk].astype(np.float32)), 'idx': e(bi.astype(np.uint16)), 'si': e(order.astype(np.uint16)), 'sw': e(w.astype(np.float32))},
  'gun': {'pos': e(gp.astype(np.float32)), 'nrm': e(gn.astype(np.float32)), 'uv': e(uv[gk].astype(np.float32)), 'idx': e(gi.astype(np.uint16)),
          'min': [round(float(v), 4) for v in gp.min(0)], 'max': [round(float(v), 4) for v in gp.max(0)],
          'mount': [-0.02, 0.05 - 0.13, 0.15 - r0 + 0.03], # in chest space: its rear end just in front of the chest
          'grip': {'R': [-0.07, -0.02, r0 + 0.035], 'L': [0.07, 0.03, r0 + 0.12]}, 'muzzle': [0, 0.03, float(gp[:, 2].max())]}}
bb = io.BytesIO(); img.resize((1024, 1024), Image.LANCZOS).save(bb, 'JPEG', quality=86); out['tex'] = 'data:image/jpeg;base64,' + base64.b64encode(bb.getvalue()).decode()
js = '/* PROTOTYPE - NOT FOR PRODUCTION */\n// Big Chopper, the Bake-Off champion (the user\'s Meshy AI model, rigged by tools/rig-chopper.py): skinned body,\n// skeleton (name, parent, rest head position) and his flamethrower as a separate mesh with its mount, hand grips and muzzle. Used by src/chopper.js.\nwindow.AI_CHOPPER = ' + json.dumps(out) + ';\n'
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'chopper.js'), 'w').write(js)
print('bones', NB, 'body verts', len(bk), 'tris', len(bi) // 3, 'gun verts', len(gk), 'tris', len(gi) // 3, 'gun length', round(L, 3), 'KB', len(js) // 1024)
print('weights per vertex >0:', np.bincount((w > 0).sum(1)))
for n in ['upper.L', 'fore.L', 'hand.L', 'chest', 'head', 'thigh.R', 'hips']: print(n, int((w[order == ix[n]] > 0.5).sum()))
