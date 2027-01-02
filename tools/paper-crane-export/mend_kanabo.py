"""The big man swung a hammer, and let go of it with his left hand in the middle of both blows. A kanabo is swung with two
hands: here the left one stays on the shaft all the way, and where the overhead blow ends the tip lies on the ground instead
of above it or in it. Then mend_hands.py finds the elbows, palms and wrists for that.

    godot --headless --path . -s tools/paper-crane-export/moves_raw.gd -- out <folder> brute       (and copy assets/common/brute.json there)
    python tools/paper-crane-export/mend_kanabo.py <folder>                                         (numpy, scipy)
    godot --headless --path . -s tools/paper-crane-export/moves_raw.gd -- in <folder> brute        (and copy brute.json back)

It starts from git show e177e96:assets/common/brute_moves.res
"""
import json
import sys

import numpy as np

import mend_hands as mh

SHAFT = 24           # the part that is the club; 18 to 26 go with it
RIGHT, LEFT = .17, .36  # metres behind the middle of the shaft where he holds it
TIP, THICK = .93, .05  # metres before it where it ends, and half of how thick it is there
LANDS = {"e_smash": (39, 57, 6)}  # from this picture to that one the tip lies on the ground; so many pictures to lift it again
BLOWS = ("e_smash", "e_sweep")


def on_shaft(rows, name):
    """The recording with the left hand on the shaft throughout"""
    rows = rows.copy(); m = len(rows); size = np.linalg.norm(rows[0, SHAFT, :, :3], axis=0); first = rows[0, SHAFT, :, :3] / size; was = rows[0, 13, :, :3]
    if name in LANDS:
        a, b, up = LANDS[name]; k = np.arange(m); much = np.clip(np.minimum(k - a + 1, (b + up - k) / up), 0, 1); much = much * much * (3 - 2 * much)
        for n in np.nonzero(much)[0]:
            y = mh.unit(rows[n, SHAFT, :, 1]); hand = rows[n, 14, :, 3]; o = rows[n, SHAFT, :, 3]; tip = o + y * TIP; far = np.linalg.norm(tip - hand); low = (THICK - hand[1]) / far; flat = mh.unit(np.array([y[0], 0, y[2]])); way = mh.unit(tip - hand)
            to = flat * np.sqrt(1 - low * low) + np.array([0, low, 0]); turn = mh.cross(way, to); by = np.arcsin(min(np.linalg.norm(turn), 1)) * much[n]; axis = mh.unit(turn)
            for q in [*range(18, 27), 14]:
                for i in range(3): rows[n, q, :, i] = mh.turn(rows[n, q, :, i], axis, np.array(by))
                rows[n, q, :, 3] = hand + mh.turn(rows[n, q, :, 3] - hand, axis, np.array(by))
    long = [np.linalg.norm(rows[0, 3, :, 3] - rows[0, 5, :, 3]), np.linalg.norm(rows[0, 5, :, 3] - rows[0, 13, :, 3])]; grip = (rows[0, 13, :, 3] - rows[0, SHAFT, :, 3]) @ first
    for n in range(m):
        now = rows[n, SHAFT, :, :3] / size; H = rows[n, SHAFT, :, 3] + now @ grip; S, E = rows[n, 3, :, 3], rows[n, 5, :, 3]; d = H - S; far = np.linalg.norm(d); d = d / far
        rows[n, 13, :, 3] = H; rows[n, 13, :, :3] = now @ first.T @ was
        pole = mh.unit((E - S) - d * ((E - S) @ d)); l = min(far, sum(long) - .002); x = (l * l + long[0] ** 2 - long[1] ** 2) / (2 * l); rows[n, 5, :, 3] = S + d * x + pole * np.sqrt(max(long[0] ** 2 - x * x, 1e-8))
    return rows, long


class Clip(mh.Clip):
    """An arm does not get longer where the club is out of reach: the club comes to it"""
    def __init__(self, rows, *rest):
        super().__init__(rows, *rest); self.a[0][:] = np.median(self.a[0]); self.b[0][:] = self.b[1][:] = np.median(self.b[1]); self.give, self.tilt = .12, .22


def main(folder):
    info = json.load(open(f"{folder}/brute.json")); raw = np.fromfile(f"{folder}/brute.raw", "<f4").reshape(-1, info["slots"], 3, 4).astype(float); mh.Clip = Clip
    for n in BLOWS:
        a, m = info["clips"][n][:2]; rows, _ = on_shaft(raw[a:a + m], n); grip = np.concatenate([rows[:, 14, :, 3], rows[:, 14, :, 3] + mh.unit(rows[:, SHAFT, :, 1])], 1)
        _, rows, _, say = mh.mend((n, rows, grip, -1, mh.SWORD["brute"], 1.2)); raw[a:a + m] = rows; print(say, flush=True)
    raw.astype("<f4").tofile(f"{folder}/brute.raw")


if __name__ == "__main__": main(sys.argv[1])
