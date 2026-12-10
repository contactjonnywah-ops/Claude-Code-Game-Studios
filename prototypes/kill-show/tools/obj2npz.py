# PROTOTYPE - NOT FOR PRODUCTION
# OBJ (one textured mesh, Meshy) -> welded arrays in a unit box: mesh.npz (pos, nrm, uv, idx), plus front and side textured views with a 0.1 grid
import sys, numpy as np
from PIL import Image
src, tex, out = sys.argv[1], sys.argv[2], sys.argv[3]
V, VT, VN, F = [], [], [], []
for line in open(src, errors='replace'):
    t = line.split()
    if not t: continue
    if t[0] == 'v': V.append([float(x) for x in t[1:4]])
    elif t[0] == 'vt': VT.append([float(x) for x in t[1:3]])
    elif t[0] == 'vn': VN.append([float(x) for x in t[1:4]])
    elif t[0] == 'f':
        c = [[int(i) if i else 0 for i in (v.split('/') + ['', ''])[:3]] for v in t[1:]]
        for k in range(1, len(c) - 1): F.append([c[0], c[k], c[k + 1]])
V, VT, VN = np.array(V), np.array(VT), np.array(VN) if VN else None; F = np.array(F)  # (tris, 3 corners, [v, vt, vn])
P = V[F[:, :, 0].ravel() - 1]; U = VT[F[:, :, 1].ravel() - 1]; U[:, 1] = 1 - U[:, 1]
if VN is not None and F[:, :, 2].min() > 0: N = VN[F[:, :, 2].ravel() - 1]
else: tp = P.reshape(-1, 3, 3); n = np.cross(tp[:, 1] - tp[:, 0], tp[:, 2] - tp[:, 0]); N = np.repeat(n, 3, 0)
c = (P.min(0) + P.max(0)) / 2; s = (P.max(0) - P.min(0)).max(); P = (P - c) / s
key = np.concatenate([np.round(P * 1e5), np.round(U * 1e5)], 1).astype(np.int64)
_, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
pos, uv = P[first].astype(np.float32), U[first].astype(np.float32); nrm = np.zeros_like(pos); np.add.at(nrm, inv, N); nrm /= np.maximum(1e-9, np.linalg.norm(nrm, axis=1))[:, None]
idx = inv.astype(np.uint32); np.savez(out + 'mesh.npz', pos=pos, nrm=nrm.astype(np.float32), uv=uv, idx=idx)
print('verts', len(pos), 'tris', len(idx) // 3, 'box', pos.min(0).round(3), pos.max(0).round(3), 'raw size', (V.max(0) - V.min(0)).round(2))
img = Image.open(tex).convert('RGB'); T = np.asarray(img); H, W = T.shape[:2]; views = []
for ax in ((0, 1), (2, 1), (0, 2)):
    im = Image.new('RGB', (500, 500), 'white'); px = im.load(); t = idx.reshape(-1, 3); depth = 3 - ax[0] - ax[1]
    order = np.argsort(pos[t].mean(1)[:, depth] * (-1 if ax == (2, 1) else 1)); rng = np.random.default_rng(0)
    for tr in t[order]:
        for w in rng.random((8, 3)):
            w /= w.sum(); p = (pos[tr] * w[:, None]).sum(0); u = (uv[tr] * w[:, None]).sum(0); col = T[min(H - 1, int(u[1] * H)), min(W - 1, int(u[0] * W))]
            x, y = int((p[ax[0]] + 0.5) * 499), int((0.5 - p[ax[1]]) * 499)
            for dx in (0, 1):
                for dy in (0, 1): px[min(499, x + dx), min(499, y + dy)] = tuple(col)
    for y in range(0, 500, 50):
        for x in range(500): px[x, y] = (255, 0, 0); px[y, x] = (0, 0, 255)
    views.append(im)
o = Image.new('RGB', (1500, 500)); [o.paste(v, (i * 500, 0)) for i, v in enumerate(views)]; o.save(out + 'views.png')
