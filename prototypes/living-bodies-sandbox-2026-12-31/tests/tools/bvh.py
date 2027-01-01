# PROTOTYPE - NOT FOR PRODUCTION
# BVH reader: joint positions a frame. Data files are read as text only.
import numpy as np
def read(path, a=None, b=None):
    head, mot = open(path).read().split("MOTION"); names, par, off, ch = [], [], [], []; st = []; end = False
    for l in head.splitlines():
        w = l.split()
        if not w: continue
        if w[0] in ("ROOT", "JOINT"): names.append(w[1]); par.append(st[-1] if st else -1); off.append(None); ch.append([]); cur = len(names) - 1
        elif w[0] == "End": names.append(names[cur] + "_end"); par.append(st[-1]); off.append(None); ch.append([]); cur = len(names) - 1
        elif w[0] == "{": st.append(cur)
        elif w[0] == "}": st.pop(); cur = st[-1] if st else 0
        elif w[0] == "OFFSET": off[cur] = [float(x) for x in w[1:4]]
        elif w[0] == "CHANNELS": ch[cur] = w[2:]
    L = mot.strip().splitlines(); dt = float(L[1].split(":")[1]); D = np.array([l.split() for l in L[2:][a:b]], float); n = len(D)
    P = np.zeros((n, len(names), 3)); R = np.zeros((n, len(names), 3, 3)); c = 0
    for j in range(len(names)):
        pos = np.tile(off[j], (n, 1)).astype(float); r = np.tile(np.eye(3), (n, 1, 1))
        for k in ch[j]:
            v = D[:, c]; c += 1; ax = "XYZ".index(k[0])
            if k.endswith("position"): pos[:, ax] = v if j == 0 else pos[:, ax] * 0 + v
            else:
                t = np.radians(v); m = np.tile(np.eye(3), (n, 1, 1)); i, q = [(1, 2), (2, 0), (0, 1)][ax]; m[:, i, i] = m[:, q, q] = np.cos(t); m[:, q, i] = np.sin(t); m[:, i, q] = -np.sin(t); r = r @ m
        if j == 0: P[:, j], R[:, j] = pos, r
        else: p = par[j]; P[:, j] = P[:, p] + np.einsum("nij,nj->ni", R[:, p], pos); R[:, j] = R[:, p] @ r
    return names, P, R, dt
if __name__ == "__main__":  # self-check: child turned 90 degrees about Z ends up to the left
    import tempfile, os
    t = "HIERARCHY\nROOT A\n{\nOFFSET 0 0 0\nCHANNELS 6 Xposition Yposition Zposition Yrotation Xrotation Zrotation\nJOINT B\n{\nOFFSET 0 1 0\nCHANNELS 3 Yrotation Xrotation Zrotation\nEnd Site\n{\nOFFSET 0 1 0\n}\n}\n}\nMOTION\nFrames: 1\nFrame Time: 0.01\n1 2 3 0 0 0 0 0 90\n"
    f = tempfile.mktemp(); open(f, "w").write(t); n, P, R, dt = read(f); os.remove(f); assert np.allclose(P[0], [[1, 2, 3], [1, 3, 3], [0, 3, 3]]), P; print("ok", n)
