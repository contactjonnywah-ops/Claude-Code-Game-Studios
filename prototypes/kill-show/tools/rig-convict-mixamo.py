# PROTOTYPE - NOT FOR PRODUCTION
# The Convict (the grunt) from the user's Mixamo-rigged Meshy GLB (Prison Yard Ghoul, Draco-compressed): its own skin weights, folded
# from Mixamo's 52 bones onto the game's 17 (fingers into the hand, toes into the foot, shoulders shared by chest and upper arm, the
# middle spine bone shared by spine and chest), so the walk, hit reactions, ragdoll and limb loss (src/foes.js) all drive it.
# usage: python3 -I tools/rig-convict-mixamo.py <model.glb>   (needs DracoPy)  -> replaces the 'convict' entry of assets/chars.js
import sys, json, struct, base64, io, numpy as np, DracoPy
from PIL import Image
b = open(sys.argv[1], 'rb').read(); L = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + L]); bin0 = 20 + L + 8
view = lambda i: b[bin0 + j['bufferViews'][i].get('byteOffset', 0): bin0 + j['bufferViews'][i].get('byteOffset', 0) + j['bufferViews'][i]['byteLength']]
pr = j['meshes'][0]['primitives'][0]; dr = pr['extensions']['KHR_draco_mesh_compression']; m = DracoPy.decode(view(dr['bufferView']))
att = {a['unique_id']: np.array(a['data']) for a in m.attributes}; A = dr['attributes']
pos = np.array(m.points, float); idx = np.array(m.faces, np.int64).ravel(); uv = att[A['TEXCOORD_0']].astype(np.float32); J = att[A['JOINTS_0']].astype(int); W = att[A['WEIGHTS_0']].astype(float)
sk = j['skins'][0]; jn = [j['nodes'][i]['name'].split(':')[-1] for i in sk['joints']]
a = j['accessors'][sk['inverseBindMatrices']]; ibm = np.frombuffer(view(a['bufferView']), np.float32, a['count'] * 16, a.get('byteOffset', 0)).reshape(-1, 4, 4)
jpos = np.array([np.linalg.inv(M.T)[:3, 3] for M in ibm])  # each joint's place in the bind (T) pose
c = (pos.min(0) + pos.max(0)) / 2; s = (pos.max(0) - pos.min(0)).max(); pos = (pos - c) / s; jpos = (jpos - c) / s; SC = s  # the game's unit box
side = lambda n: ('R' if jpos[jn.index(n)][0] > 0 else 'L')  # '.L' is the -x side, as the game's hidden body parts
B = [('hips', -1, 'Hips'), ('spine', 0, 'Spine'), ('chest', 1, 'Spine2'), ('neck', 2, 'Neck'), ('head', 3, 'Head')]
for mx in ('Left', 'Right'):
    sd = side(mx + 'Arm'); k = len(B); B += [('upper.' + sd, 2, mx + 'Arm'), ('fore.' + sd, k, mx + 'ForeArm'), ('hand.' + sd, k + 1, mx + 'Hand')]
for mx in ('Left', 'Right'):
    sd = side(mx + 'UpLeg'); k = len(B); B += [('thigh.' + sd, 0, mx + 'UpLeg'), ('shin.' + sd, k, mx + 'Leg'), ('foot.' + sd, k + 1, mx + 'Foot')]
ix = {n: i for i, (n, _, _) in enumerate(B)}; fold = np.zeros((len(jn), len(B)))  # how each Mixamo bone's weight is shared out
for i, n in enumerate(jn):
    for g, (name, _, mxn) in enumerate(B):
        if n == mxn: fold[i, g] = 1
    if n == 'Spine1': fold[i, ix['spine']] = fold[i, ix['chest']] = 0.5
    for mx in ('Left', 'Right'):
        sd = side(mx + 'Arm') if 'Leg' not in n and 'Foot' not in n and 'Toe' not in n else side(mx + 'UpLeg')
        if n == mx + 'Shoulder': fold[i, ix['chest']] = 0.5; fold[i, ix['upper.' + sd]] = 0.5
        if n.startswith(mx + 'Hand') and n != mx + 'Hand': fold[i, ix['hand.' + sd]] = 1
        if n.startswith(mx + 'Toe'): fold[i, ix['foot.' + sd]] = 1
    if n.startswith('HeadTop'): fold[i, ix['head']] = 1
    if fold[i].sum() == 0: raise SystemExit('unmapped bone ' + n)
Wf = np.zeros((len(pos), len(B))); np.add.at(Wf, np.repeat(np.arange(len(pos)), 4), (W.ravel()[:, None] * fold[J.ravel()]))
order = np.argsort(-Wf, 1)[:, :4]; w = np.take_along_axis(Wf, order, 1); w[w < 0.01] = 0; w /= np.maximum(1e-9, w.sum(1, keepdims=True))
heads = [[round(float(v), 4) for v in jpos[jn.index(mxn)]] for _, _, mxn in B]
t = idx.reshape(-1, 3); dom = order[:, 0]; e = lambda x: base64.b64encode(np.ascontiguousarray(x).tobytes()).decode()
chain = {'armL': ['upper.L', 'fore.L', 'hand.L'], 'armR': ['upper.R', 'fore.R', 'hand.R'], 'legL': ['thigh.L', 'shin.L', 'foot.L'], 'legR': ['thigh.R', 'shin.R', 'foot.R'], 'head': ['head']}
limbs = {k: e(t[np.isin(dom, [ix[q] for q in bs])[t].all(1)].ravel().astype(np.uint16)) for k, bs in chain.items()}  # what flies off when a limb goes
_, pinv = np.unique(np.round(pos * 1e5).astype(np.int64), axis=0, return_inverse=True); pinv = pinv.ravel()
fn = np.cross(pos[t[:, 1]] - pos[t[:, 0]], pos[t[:, 2]] - pos[t[:, 0]]); acc = np.zeros((pinv.max() + 1, 3)); np.add.at(acc, pinv[t].ravel(), np.repeat(fn, 3, 0))
nrm = (acc / np.maximum(1e-12, np.linalg.norm(acc, axis=1))[:, None])[pinv].astype(np.float32)  # smooth shading across texture seams
tx = j['textures'][j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]; src = tx.get('extensions', {}).get('EXT_texture_webp', {}).get('source', tx.get('source'))
img = Image.open(io.BytesIO(view(j['images'][src]['bufferView']))).convert('RGB'); bb = io.BytesIO(); img.resize((1024, 1024), Image.LANCZOS).save(bb, 'JPEG', quality=85)
ent = {'bones': [[n, p, h] for (n, p, _), h in zip(B, heads)], 'si': e(order.astype(np.uint16)), 'sw': e(w.astype(np.float32)), 'limbs': limbs,
       'pos': e(pos.astype(np.float32)), 'nrm': e(nrm), 'uv': e(uv), 'idx': e(idx.astype(np.uint16)), 'idx32': False, 'flipY': True,
       'tex': 'data:image/jpeg;base64,' + base64.b64encode(bb.getvalue()).decode(), 'min': [round(float(v), 4) for v in pos.min(0)], 'max': [round(float(v), 4) for v in pos.max(0)]}
p = 'assets/chars.js'; s = open(p).read(); i0 = s.index('"convict": {'); k = s.index('{', i0); d = 0
for q in range(k, len(s)):
    d += {'{': 1, '}': -1}.get(s[q], 0)
    if d == 0: break
open(p, 'w').write(s[:i0] + '"convict": ' + json.dumps(ent) + s[q + 1:])
print('verts', len(pos), 'tris', len(t), 'bones', [b_[0] for b_ in B], 'heads', heads[:6])
# ---- the clips: each Mixamo clip sampled at a fixed rate and retargeted onto the game's bones (rest = no rotation, at the bind heads):
# a game bone's world transform is the Mixamo bone's bind-to-now transform (joint world x inverse bind) moved into the game's unit box,
# then times its own bind head; its local rotation is that against its parent's. Stored as quaternions per frame (+ the hips' height).
def quat_mat(q):
    x, y, z, w = q; return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
def mat_quat(M):
    t = np.trace(M)
    if t > 0: S = np.sqrt(t + 1) * 2; return np.array([(M[2, 1] - M[1, 2]) / S, (M[0, 2] - M[2, 0]) / S, (M[1, 0] - M[0, 1]) / S, S / 4])
    i = int(np.argmax(np.diag(M))); jn_, kn_ = (i + 1) % 3, (i + 2) % 3; S = np.sqrt(1 + M[i, i] - M[jn_, jn_] - M[kn_, kn_]) * 2; q = np.zeros(4); q[i] = S / 4; q[3] = (M[kn_, jn_] - M[jn_, kn_]) / S; q[jn_] = (M[jn_, i] + M[i, jn_]) / S; q[kn_] = (M[kn_, i] + M[i, kn_]) / S; return q
def acc(i):
    a = j['accessors'][i]; n = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']]; return np.frombuffer(view(a['bufferView']), np.float32, a['count'] * n, a.get('byteOffset', 0)).reshape(a['count'], n) if n > 1 else np.frombuffer(view(a['bufferView']), np.float32, a['count'], a.get('byteOffset', 0))
nodes = j['nodes']; parent = {}
for i, nd in enumerate(nodes):
    for ch in nd.get('children', []): parent[ch] = i
def trs(nd, T=None, R=None, S=None):
    M = np.eye(4); M[:3, :3] = quat_mat(R if R is not None else nd.get('rotation', [0, 0, 0, 1])) * np.array(S if S is not None else nd.get('scale', [1, 1, 1])); M[:3, 3] = T if T is not None else nd.get('translation', [0, 0, 0]); return M
N = np.eye(4); N[:3, :3] /= SC; N[:3, 3] = -c / SC; Ni = np.linalg.inv(N); jid = [sk['joints'][jn.index(mx)] for _, _, mx in B]
ibmB = [ibm[jn.index(mx)].T for _, _, mx in B]; clips = {}; want = {'Walking': 30, 'Running': 30, 'Forward_punch': 30, 'Punch_Combo': 30, 'Short_Breathe_and_Look_Around': 15, 'Death': 30}
for an in j['animations']:
    if an['name'] not in want: continue
    ch = {}; tmax = 0
    for cc in an['channels']:
        smp = an['samplers'][cc['sampler']]; ti = acc(smp['input']); vo = acc(smp['output']); ch[(cc['target']['node'], cc['target']['path'])] = (ti, vo); tmax = max(tmax, ti[-1])
    fps = want[an['name']]; nf = max(2, int(round(tmax * fps)) + 1); Q = np.zeros((nf, len(B), 4), np.float32); HP = np.zeros((nf, 3), np.float32)
    def sample(key, t, d):
        if key not in ch: return d
        ti, vo = ch[key]; k = int(np.clip(np.searchsorted(ti, t) - 1, 0, len(ti) - 2)); u = float(np.clip((t - ti[k]) / max(1e-9, ti[k + 1] - ti[k]), 0, 1)); a_, b_ = vo[k], vo[k + 1]
        if key[1] == 'rotation': b_ = b_ if np.dot(a_, b_) >= 0 else -b_; q = a_ * (1 - u) + b_ * u; return q / np.linalg.norm(q)
        return a_ * (1 - u) + b_ * u
    for f in range(nf):
        t = min(tmax, f / fps); cache = {}
        def world(i):
            if i in cache: return cache[i]
            nd = nodes[i]; M = trs(nd, sample((i, 'translation'), t, None), sample((i, 'rotation'), t, None), sample((i, 'scale'), t, None)); M = (world(parent[i]) @ M) if i in parent else M; cache[i] = M; return M
        Wg = []
        for g, (name, p, _) in enumerate(B):
            D = N @ world(jid[g]) @ ibmB[g] @ Ni; Hm = np.eye(4); Hm[:3, 3] = heads[g]; Wg.append(D @ Hm)
        for g, (name, p, _) in enumerate(B):
            L_ = Wg[g] if p < 0 else np.linalg.inv(Wg[p]) @ Wg[g]; R3 = L_[:3, :3]; U_, _, Vt = np.linalg.svd(R3); Q[f, g] = mat_quat(U_ @ Vt)
        HP[f] = Wg[0][:3, 3]
    HP[:, 0] = heads[0][0]; HP[:, 2] = heads[0][2] # in place: the game moves the enemy itself
    hit = None
    if 'punch' in an['name'].lower(): # when the fist is furthest forward: the punch's hit
        hb = [i_ for i_, (n_, _, _) in enumerate(B) if n_.startswith('hand.')]; reach_ = []
        for f in range(nf):
            Rw = [None] * len(B); Pw = [None] * len(B)
            for g, (n_, p_, _) in enumerate(B):
                if p_ < 0: Rw[g] = quat_mat(Q[f, g]); Pw[g] = HP[f].astype(float)
                else: Rw[g] = Rw[p_] @ quat_mat(Q[f, g]); Pw[g] = Pw[p_] + Rw[p_] @ (np.array(heads[g]) - np.array(heads[p_]))
            reach_.append(max(Pw[i_][2] for i_ in hb))
        hit = round(int(np.argmax(reach_)) / fps, 3)
    clips[an['name']] = {'fps': fps, 'n': nf, 'q': e(Q.astype(np.float32)), 'hip': e(HP.astype(np.float32)), 'hit': hit}
    print(an['name'], nf, 'frames')
p = 'assets/chars.js'; s2 = open(p).read(); i0 = s2.index('"convict": {'); k = s2.index('{', i0); d = 0
for q in range(k, len(s2)):
    d += {'{': 1, '}': -1}.get(s2[q], 0)
    if d == 0: break
ent['clips'] = clips; open(p, 'w').write(s2[:i0] + '"convict": ' + json.dumps(ent) + s2[q + 1:])
