# PROTOTYPE - NOT FOR PRODUCTION
# The Midnight Carbine (the gunner's gun): its mesh turned into gun space (muzzle along +z, top up +y, side x), centred on the middle of
# its length (unit length), written as the 'carbine' entry of assets/models.js with its grips and muzzle in that space.
import json, base64, io, numpy as np
from PIL import Image
D = '/tmp/claude-0/-home-user-Claude-Code-Game-Studios/762f135d-4427-57d8-bb47-eb1734f58ea5/scratchpad/carbine/'
Z = np.load(D + 'mesh.npz'); pos, nrm, uv, idx = Z['pos'], Z['nrm'], Z['uv'], Z['idx']
M = lambda a: np.stack([a[:, 2], a[:, 0], a[:, 1]], 1)  # old (x, y, z) -> new (z, x, y): old +y (muzzle) becomes +z, old +x (away from the magazine) becomes up
P, N = M(pos), M(nrm); c = (P.min(0) + P.max(0)) / 2; P = P - c
g = lambda x, y, z: [round(float(v), 4) for v in (np.array([z, x, y]) - c)]  # a point read off the front view (old x, y, z) into gun space
img = Image.open(D + '../carbine_in/Meshy_AI_Midnight_Carbine_20261210_texture_obj/Meshy_AI_Midnight_Carbine_20261210_texture.png').convert('RGB'); bb = io.BytesIO(); img.resize((512, 512), Image.LANCZOS).save(bb, 'JPEG', quality=86)
e = lambda a: base64.b64encode(np.ascontiguousarray(a).tobytes()).decode()
ent = {'pos': e(P.astype(np.float32)), 'nrm': e(N.astype(np.float32)), 'uv': e(uv.astype(np.float32)), 'idx': e(idx.astype(np.uint16)), 'idx32': False, 'tex': 'data:image/jpeg;base64,' + base64.b64encode(bb.getvalue()).decode(),
       'min': [round(float(v), 4) for v in P.min(0)], 'max': [round(float(v), 4) for v in P.max(0)],
       'grip': {'R': g(-0.12, -0.15, 0), 'L': g(0.04, 0.18, 0)}, 'muzzle': g(0.04, 0.5, 0), 'butt': g(0.0, -0.48, 0)}
p = '/home/user/Claude-Code-Game-Studios/prototypes/kill-show/assets/models.js'; s = open(p).read(); h = 'window.AI_MODELS = {'
if '"carbine": {' in s: raise SystemExit('already there')
s = s.replace(h, h + '"carbine": ' + json.dumps(ent) + ', '); open(p, 'w').write(s); print('carbine', len(P), 'verts; grips', ent['grip'], 'muzzle', ent['muzzle'], 'butt', ent['butt'], 'KB', len(s) >> 10)
