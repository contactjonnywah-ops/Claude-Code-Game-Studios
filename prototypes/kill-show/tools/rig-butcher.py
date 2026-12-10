# PROTOTYPE - NOT FOR PRODUCTION
# The Butcher: welded mesh (mesh.npz from fbx.mjs + weld), skeleton for his T-pose, bone weights by distance with region gates,
# his two cleavers cut out as their own triangle lists; written as the 'butcher' entry of assets/models.js.
import json, base64, io, numpy as np
from PIL import Image
D = '/tmp/claude-0/-home-user-Claude-Code-Game-Studios/762f135d-4427-57d8-bb47-eb1734f58ea5/scratchpad/butcher/'
Z = np.load(D + 'mesh.npz'); pos, nrm, uv, idx = Z['pos'], Z['nrm'], Z['uv'], Z['idx']
img = Image.open(D + '../butcher_in/Meshy_AI_Butcher_s_Wrath_20261209_texture_fbx/Meshy_AI_Butcher_s_Wrath_20261209_texture.png').convert('RGB')
# faces +z; '.L' is the -x side (as the game's hidden body parts armL / legL)
B = [('hips', -1, (0, -0.12, -0.08)), ('spine', 0, (0, -0.02, -0.06)), ('chest', 1, (0, 0.09, -0.04)), ('neck', 2, (0, 0.19, -0.02)), ('head', 3, (0, 0.23, 0.0))]
for n, s in (('L', -1), ('R', 1)):
    c = len(B); B += [('upper.' + n, 2, (s * 0.17, 0.16, -0.02)), ('fore.' + n, c, (s * 0.32, 0.13, 0.0)), ('hand.' + n, c + 1, (s * 0.43, 0.11, 0.02))]
for n, s in (('L', -1), ('R', 1)):
    c = len(B); B += [('thigh.' + n, 0, (s * 0.09, -0.16, -0.08)), ('shin.' + n, c, (s * 0.1, -0.29, -0.08)), ('foot.' + n, c + 1, (s * 0.11, -0.39, -0.08))]
NB = len(B); H = np.array([b[2] for b in B], float); names = [b[0] for b in B]; ix = {n: i for i, n in enumerate(names)}
END = {'head': (0, 0.44, 0.0), 'hand.L': (-0.42, -0.12, 0.02), 'hand.R': (0.42, -0.12, 0.02), 'foot.L': (-0.11, -0.44, 0.04), 'foot.R': (0.11, -0.44, 0.04)}
tail = np.zeros((NB, 3))
for i, (n, p, h) in enumerate(B):
    kids = [j for j, b in enumerate(B) if b[1] == i and not b[0].startswith('upper') and not b[0].startswith('thigh')]
    tail[i] = END[n] if n in END else (H[kids[0]] if kids else H[i] + (0, 0.05, 0))
def segdist(P, a, b):
    ab = b - a; t = np.clip(((P - a) @ ab) / max(1e-9, ab @ ab), 0, 1); return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)
P = pos; Dd = np.stack([segdist(P, H[i], tail[i]) for i in range(NB)], 1)
x, y, z = P[:, 0], P[:, 1], P[:, 2]; side = np.where(x < 0, 'L', 'R')
arm = (np.abs(x) > 0.21) & (y > -0.25); apron = (y > -0.2) & (y < -0.1) & (np.abs(x) < 0.2) & (z > 0.02)
leg = (y < -0.11) & ~arm & ~apron; head = (y > 0.18) & (np.abs(x) < 0.14)
pen = np.full_like(Dd, 5.0)
for k, n in enumerate(names):
    if n in ('hips', 'spine', 'chest'): pen[~arm & ~head & ~leg, k] = 1
    if n in ('neck', 'head'): pen[head, k] = 1
    if n == 'chest': pen[head & (y < 0.22), k] = 1; pen[arm & (np.abs(x) < 0.25), k] = 1
    if n.split('.')[0] in ('upper', 'fore', 'hand'): pen[arm & (side == n[-1]), k] = 1
    if n.split('.')[0] in ('thigh', 'shin', 'foot'): pen[leg & (side == n[-1]), k] = 1
    if n == 'hips': pen[leg & (y > -0.18), k] = 1; pen[apron, k] = 1
Dp = Dd * pen; order = np.argsort(Dp, 1)[:, :4]; d4 = np.take_along_axis(Dp, order, 1)
w = 1 / (d4 + 0.012) ** 4; w /= w.sum(1, keepdims=True); w[w < 0.02] = 0; w /= w.sum(1, keepdims=True)
t = idx.reshape(-1, 3); cen = pos[t].mean(1); clv = (np.abs(cen[:, 0]) > 0.33) & (cen[:, 1] < 0.05)
e = lambda a: base64.b64encode(np.ascontiguousarray(a).tobytes()).decode()
props = {'cleaver.L': e(t[clv & (cen[:, 0] < 0)].ravel().astype(np.uint16)), 'cleaver.R': e(t[clv & (cen[:, 0] > 0)].ravel().astype(np.uint16))}
body = t[~clv]
dom = order[:, 0]; chain = {'armL': ['upper.L', 'fore.L', 'hand.L'], 'armR': ['upper.R', 'fore.R', 'hand.R'], 'legL': ['thigh.L', 'shin.L', 'foot.L'], 'legR': ['thigh.R', 'shin.R', 'foot.R'], 'head': ['head']}
limbs = {k: e(body[np.isin(dom, [ix[b] for b in bs])[body].all(1)].ravel().astype(np.uint16)) for k, bs in chain.items()}
bb = io.BytesIO(); img.resize((1024, 1024), Image.LANCZOS).save(bb, 'JPEG', quality=85)
ent = {'bones': [[n, p, [round(float(v), 4) for v in h]] for n, p, h in B], 'si': e(order.astype(np.uint16)), 'sw': e(w.astype(np.float32)), 'limbs': limbs, 'props': props,
       'pos': e(pos.astype(np.float32)), 'nrm': e(nrm.astype(np.float32)), 'uv': e(uv.astype(np.float32)), 'idx': e(body.ravel().astype(np.uint16)), 'idx32': False,
       'tex': 'data:image/jpeg;base64,' + base64.b64encode(bb.getvalue()).decode(), 'min': [round(float(v), 4) for v in pos.min(0)], 'max': [round(float(v), 4) for v in pos.max(0)]}
p = '/home/user/Claude-Code-Game-Studios/prototypes/kill-show/assets/models.js'; s = open(p).read(); h = 'window.AI_MODELS = {'
if '"butcher": {' in s: raise SystemExit('already there')
s = s.replace(h, h + '"butcher": ' + json.dumps(ent) + ', '); open(p, 'w').write(s)
print('cleaver tris', int(clv.sum()), 'body', len(body), {n: int((w[order == ix[n]] > 0.5).sum()) for n in names}, 'KB', len(s) >> 10)
