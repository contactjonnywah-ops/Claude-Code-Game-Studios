# PROTOTYPE - NOT FOR PRODUCTION
# Sous chef: skeleton for the posed (not T-posed) model, bone weights by distance to each bone with region gates, written into
# the 'chef' entry of assets/models.js as bones / si / sw (4 influences per vertex) plus 'limbs': static triangle lists per limb.
import sys, json, base64, re, numpy as np
sys.path.insert(0, '/tmp/claude-0/-home-user-Claude-Code-Game-Studios/762f135d-4427-57d8-bb47-eb1734f58ea5/scratchpad')
import glb2entry as G
pos, nrm, uv, idx, img = G.load('/root/.claude/uploads/762f135d-4427-57d8-bb47-eb1734f58ea5/152be555-Meshy_AI_Undead_Butcher_20261209_texture.glb')
# faces +z; '.L' is the -x side (as the game's hidden body parts armL / legL), '.R' the +x side, which holds the knife
B = [('hips', -1, (-0.02, -0.12, -0.03)), ('spine', 0, (-0.02, -0.01, 0.0)), ('chest', 1, (-0.02, 0.1, 0.05)), ('neck', 2, (-0.03, 0.19, 0.1)), ('head', 3, (-0.04, 0.24, 0.13))]
ARM = {'L': [(-0.19, 0.19, 0.05), (-0.32, 0.11, 0.05), (-0.44, 0.07, 0.05)], 'R': [(0.17, 0.19, 0.05), (0.30, 0.07, 0.06), (0.42, -0.05, 0.07)]}
LEG = {'L': [(-0.11, -0.14, -0.04), (-0.2, -0.3, 0.0), (-0.27, -0.43, -0.08)], 'R': [(0.08, -0.14, -0.04), (0.15, -0.3, 0.0), (0.22, -0.44, -0.08)]}
for n in 'LR':
    c = len(B); B += [('upper.' + n, 2, ARM[n][0]), ('fore.' + n, c, ARM[n][1]), ('hand.' + n, c + 1, ARM[n][2])]
for n in 'LR':
    c = len(B); B += [('thigh.' + n, 0, LEG[n][0]), ('shin.' + n, c, LEG[n][1]), ('foot.' + n, c + 1, LEG[n][2])]
NB = len(B); H = np.array([b[2] for b in B], float); names = [b[0] for b in B]; ix = {n: i for i, n in enumerate(names)}
END = {'head': (-0.04, 0.5, 0.12), 'hand.L': (-0.5, 0.05, 0.05), 'hand.R': (0.47, -0.12, 0.07), 'foot.L': (-0.31, -0.5, 0.05), 'foot.R': (0.27, -0.5, 0.05)}
tail = np.zeros((NB, 3))
for i, (n, p, h) in enumerate(B):
    kids = [j for j, b in enumerate(B) if b[1] == i and not b[0].startswith('upper') and not b[0].startswith('thigh')]
    tail[i] = END[n] if n in END else (H[kids[0]] if kids else H[i] + (0, 0.05, 0))
def segdist(P, a, b):
    ab = b - a; t = np.clip(((P - a) @ ab) / max(1e-9, ab @ ab), 0, 1); return np.linalg.norm(P - (a + t[:, None] * ab), axis=1)
P = pos; D = np.stack([segdist(P, H[i], tail[i]) for i in range(NB)], 1)
x, y, z = P[:, 0], P[:, 1], P[:, 2]; side = np.where(x < 0, 'L', 'R')
arm = ((np.abs(x) > 0.21) & (y > -0.12)) | ((x > 0.3) & (y > -0.26))
apron = (y > -0.33) & (y < -0.12) & (np.abs(x) < 0.18) & (z > 0.0)
leg = (y < -0.13) & ~arm & ~apron; head = (y > 0.19) & (np.abs(x) < 0.16)
pen = np.full_like(D, 5.0)
for k, n in enumerate(names):
    if n in ('hips', 'spine', 'chest'): pen[~arm & ~head & ~leg, k] = 1
    if n in ('neck', 'head'): pen[head, k] = 1
    if n == 'chest': pen[head & (y < 0.24), k] = 1
    if n.split('.')[0] in ('upper', 'fore', 'hand'): pen[arm & (side == n[-1]), k] = 1
    if n == 'chest' : pen[arm & (np.abs(x) < 0.25), k] = 1
    if n.split('.')[0] in ('thigh', 'shin', 'foot'): pen[leg & (side == n[-1]), k] = 1
    if n == 'hips': pen[leg & (y > -0.2), k] = 1; pen[apron, k] = 1
Dp = D * pen; order = np.argsort(Dp, 1)[:, :4]; d4 = np.take_along_axis(Dp, order, 1)
w = 1 / (d4 + 0.012) ** 4; w /= w.sum(1, keepdims=True); w[w < 0.02] = 0; w /= w.sum(1, keepdims=True)
# limbs: the triangles whose vertices all lean on one limb chain (or the head), for the pieces that fly off when the hidden body loses one
dom = order[:, 0]; chain = {'armL': ['upper.L', 'fore.L', 'hand.L'], 'armR': ['upper.R', 'fore.R', 'hand.R'], 'legL': ['thigh.L', 'shin.L', 'foot.L'], 'legR': ['thigh.R', 'shin.R', 'foot.R'], 'head': ['head']}
t = idx.reshape(-1, 3); e = lambda a: base64.b64encode(np.ascontiguousarray(a).tobytes()).decode(); limbs = {}
for k, bs in chain.items():
    m = np.isin(dom, [ix[b] for b in bs]); limbs[k] = e(t[m[t].all(1)].ravel().astype(np.uint16))
rig = {'bones': [[n, p, [round(float(v), 4) for v in h]] for n, p, h in B], 'si': e(order.astype(np.uint16)), 'sw': e(w.astype(np.float32)), 'limbs': limbs}
p = '/home/user/Claude-Code-Game-Studios/prototypes/kill-show/assets/models.js'; s = open(p).read(); i = s.index('"chef": {') + len('"chef": {')
s = s[:i] + json.dumps(rig)[1:-1] + ', ' + s[i:] if '"chef": {"bones"' not in s else s
open(p, 'w').write(s)
print('bones', NB, {n: int((w[order == ix[n]] > 0.5).sum()) for n in names}, {k: len(base64.b64decode(v)) // 6 for k, v in limbs.items()})
