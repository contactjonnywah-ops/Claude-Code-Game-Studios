# PROTOTYPE - NOT FOR PRODUCTION
# Recorded getting up as addons/living_bodies/rises.json. Run: python3 -I tests/tools/make_rises.py <folder with humanoid3d_getup_*.txt>
# A row: hips 3, pelvis up 3 and front 3, ribs up 3 and front 3, head up 3, then for left and right: ankle 3, toe direction 3, knee pole 3, hand 3, elbow pole 3.
# Ahead, up, left; lengths in leg lengths; from the ground under the hips of the first row
import sys, pathlib; sys.path.insert(0, str(pathlib.Path(__file__).parent)); from people_read import *
DT = .05; out = {'dt': DT}
for name, f, a, b in (('back', 'humanoid3d_getup_faceup.txt', 1.80, 3.66), ('belly', 'humanoid3d_getup_facedown.txt', .45, 2.95)):
    t, P, R, _ = load(pathlib.Path(sys.argv[1]) / f); T = np.concatenate([[0], np.cumsum(t[:-1])]); at = np.arange(a, b + 1e-6, DT); leg = .4215 + .4099
    def s(c): return np.stack([np.interp(at, T, np.convolve(np.pad(c[:, i], 3, 'edge'), np.ones(7) / 7, 'valid')) for i in range(3)], 1)
    end = (P['lank'][-5] + P['rank'][-5]) / 2; ahead = R['root'][-5][:, 0] * [1, 0, 1]; ahead /= np.linalg.norm(ahead)   # he ends facing straight ahead
    B = np.stack([ahead, [0, 1, 0], -np.cross(ahead, [0, 1, 0])]); hips = s((P['lhip'] + P['rhip']) / 2); o = hips[0] * [1, 0, 1]
    u = lambda c: (lambda v: v / np.linalg.norm(v, axis=1, keepdims=True))(s(c) @ B.T)
    low = min(P[x][-5][1] for x in ('lhee', 'rhee', 'ltoe', 'rtoe')); g = np.array([0, low, 0])
    row = [(hips - o - g) @ B.T / leg, u(R['root'][:, :, 1]), u(R['root'][:, :, 0]), u(R['chest'][:, :, 1]), u(R['chest'][:, :, 0]), u(R['neck'][:, :, 1])]
    for e, q in enumerate('lr'):
        ank = (s(P[q + 'ank']) - o - g) @ B.T / leg
        row += [ank, u(R[q + 'foo'][:, :, 0]), (s(P[q + 'kne'] - (P[q + 'hip'] + P[q + 'ank']) / 2)) @ B.T / leg, (s(P[q + 'han']) - o - g) @ B.T / leg, s(P[q + 'elb'] - (P[q + 'sho'] + P[q + 'han']) / 2) @ B.T / leg]
    rows = np.concatenate(row, 1); out[name] = np.round(rows, 3).tolist()
    print(name, rows.shape, 'hips', rows[[0, -1], :3].round(2).tolist(), 'ankles end', rows[-1, 18:21].round(2).tolist(), rows[-1, 33:36].round(2).tolist())
json.dump(out, open(pathlib.Path(__file__).resolve().parents[2] / 'addons/living_bodies/rises.json', 'w'), separators=(',', ':'))
