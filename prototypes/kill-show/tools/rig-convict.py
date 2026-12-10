# PROTOTYPE - NOT FOR PRODUCTION
# The Convict (the grunt): welded mesh (mesh.npz from fbx-butcher.mjs + weld), skeleton for his T-pose, bone weights by distance with
# region gates; written as the 'convict' entry of assets/models.js.
import json, base64, io, numpy as np
from PIL import Image
D = '/tmp/claude-0/-home-user-Claude-Code-Game-Studios/762f135d-4427-57d8-bb47-eb1734f58ea5/scratchpad/convict/'
Z = np.load(D + 'mesh.npz'); pos, nrm, uv, idx = Z['pos'], Z['nrm'], Z['uv'], Z['idx']
img = Image.open(D + '../convict_in/Meshy_AI_model_20261210_texture_fbx/Meshy_AI_model_20261210_texture.png').convert('RGB')
# faces +z; '.L' is the -x side (as the game's hidden body parts armL / legL)
B = [('hips', -1, (0, -0.03, 0)), ('spine', 0, (0, 0.06, 0)), ('chest', 1, (0, 0.17, 0)), ('neck', 2, (0, 0.29, 0)), ('head', 3, (0, 0.33, 0.01))]
for n, s_ in (('L', -1), ('R', 1)):
    c = len(B); B += [('upper.' + n, 2, (s_ * 0.155, 0.232, 0)), ('fore.' + n, c, (s_ * 0.34, 0.24, 0)), ('hand.' + n, c + 1, (s_ * 0.46, 0.235, 0))]
for n, s_ in (('L', -1), ('R', 1)):
    c = len(B); B += [('thigh.' + n, 0, (s_ * 0.07, -0.05, 0)), ('shin.' + n, c, (s_ * 0.075, -0.22, 0)), ('foot.' + n, c + 1, (s_ * 0.08, -0.39, 0))]
SMOOTH = 18  # weight smoothing passes (more on the convict: his T-posed arms are lowered a long way, so the shoulder needs a wide blend)
NB = len(B); H = np.array([b[2] for b in B], float); names = [b[0] for b in B]; ix = {n: i for i, n in enumerate(names)}
END = {'head': (0, 0.44, 0.01), 'hand.L': (-0.5, 0.23, 0), 'hand.R': (0.5, 0.23, 0), 'foot.L': (-0.08, -0.44, 0.08), 'foot.R': (0.08, -0.44, 0.08)}
tail = np.zeros((NB, 3))
for i, (n, p, h) in enumerate(B):
    kids = [j for j, b in enumerate(B) if b[1] == i and not b[0].startswith('upper') and not b[0].startswith('thigh')]
    tail[i] = END[n] if n in END else (H[kids[0]] if kids else H[i] + (0, 0.05, 0))
def segdist(P, a, b):
    ab = b - a; t = np.clip(((P - a) @ ab) / max(1e-9, ab @ ab), 0, 1); return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)
P = pos; Dd = np.stack([segdist(P, H[i], tail[i]) for i in range(NB)], 1)
x, y, z = P[:, 0], P[:, 1], P[:, 2]; side = np.where(x < 0, 'L', 'R')
arm = (np.abs(x) > 0.155) & (y > 0.12); apron = np.zeros(len(x), bool)
leg = (y < -0.04) & ~arm; head = (y > 0.3) & (np.abs(x) < 0.11)
pen = np.full_like(Dd, 5.0)
for k, n in enumerate(names):
    if n in ('hips', 'spine', 'chest'): pen[~arm & ~head & ~leg, k] = 1
    if n in ('neck', 'head'): pen[head, k] = 1
    if n == 'chest': pen[head & (y < 0.34), k] = 1; pen[arm & (np.abs(x) < 0.25), k] = 1
    if n.split('.')[0] in ('upper', 'fore', 'hand'): pen[arm & (side == n[-1]), k] = 1
    if n.split('.')[0] in ('thigh', 'shin', 'foot'): pen[leg & (side == n[-1]), k] = 1
    if n == 'hips': pen[leg & (y > -0.1), k] = 1
Dp = Dd * pen; order = np.argsort(Dp, 1)[:, :4]; d4 = np.take_along_axis(Dp, order, 1)
w = 1 / (d4 + 0.012) ** 4; w /= w.sum(1, keepdims=True); w[w < 0.02] = 0; w /= w.sum(1, keepdims=True)
# smooth the weights over the surface (each vertex averages with its neighbours, a few passes) so joints bend over a band of skin
# instead of hinging at one ring of vertices; then keep each vertex's four strongest bones again
Wf = np.zeros((len(pos), NB)); np.put_along_axis(Wf, order, w, 1); tri = idx.reshape(-1, 3)
nb = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]); nb = np.concatenate([nb, nb[:, ::-1]])
deg = np.bincount(nb[:, 0], minlength=len(pos)).astype(float)[:, None]
for _ in range(SMOOTH):
    acc = np.zeros_like(Wf); np.add.at(acc, nb[:, 0], Wf[nb[:, 1]]); Wf = 0.5 * Wf + 0.5 * acc / np.maximum(deg, 1)
order = np.argsort(-Wf, 1)[:, :4]; w = np.take_along_axis(Wf, order, 1); w[w < 0.015] = 0; w /= w.sum(1, keepdims=True)
t = idx.reshape(-1, 3); cen = pos[t].mean(1); clv = np.zeros(len(t), bool)
e = lambda a: base64.b64encode(np.ascontiguousarray(a).tobytes()).decode()
props = {}
body = t[~clv]
dom = order[:, 0]; chain = {'armL': ['upper.L', 'fore.L', 'hand.L'], 'armR': ['upper.R', 'fore.R', 'hand.R'], 'legL': ['thigh.L', 'shin.L', 'foot.L'], 'legR': ['thigh.R', 'shin.R', 'foot.R'], 'head': ['head']}
limbs = {k: e(body[np.isin(dom, [ix[b] for b in bs])[body].all(1)].ravel().astype(np.uint16)) for k, bs in chain.items()}
bb = io.BytesIO(); img.resize((1024, 1024), Image.LANCZOS).save(bb, 'JPEG', quality=85)
_, pinv = np.unique(np.round(pos * 1e5).astype(np.int64), axis=0, return_inverse=True); pinv = pinv.ravel(); tr = idx.reshape(-1, 3)
fnrm = np.cross(pos[tr[:, 1]] - pos[tr[:, 0]], pos[tr[:, 2]] - pos[tr[:, 0]]); acc = np.zeros((pinv.max() + 1, 3)); np.add.at(acc, pinv[tr].ravel(), np.repeat(fnrm, 3, 0))
nrm = (acc / np.maximum(1e-12, np.linalg.norm(acc, axis=1))[:, None])[pinv].astype(np.float32)  # smooth shading across texture seams
ent = {'bones': [[n, p, [round(float(v), 4) for v in h]] for n, p, h in B], 'si': e(order.astype(np.uint16)), 'sw': e(w.astype(np.float32)), 'limbs': limbs,
       'pos': e(pos.astype(np.float32)), 'nrm': e(nrm.astype(np.float32)), 'uv': e(uv.astype(np.float32)), 'idx': e(body.ravel().astype(np.uint16)), 'idx32': False,
       'tex': 'data:image/jpeg;base64,' + base64.b64encode(bb.getvalue()).decode(), 'min': [round(float(v), 4) for v in pos.min(0)], 'max': [round(float(v), 4) for v in pos.max(0)]}
p = '/home/user/Claude-Code-Game-Studios/prototypes/kill-show/assets/chars.js'; s = open(p).read(); h = 'Object.assign(window.AI_MODELS = window.AI_MODELS || {}, {'
if '"convict": {' in s: raise SystemExit('already there')
s = s.replace(h, h + '"convict": ' + json.dumps(ent) + ', '); open(p, 'w').write(s)
print('cleaver tris', int(clv.sum()), 'body', len(body), {n: int((w[order == ix[n]] > 0.5).sum()) for n in names}, 'KB', len(s) >> 10)
