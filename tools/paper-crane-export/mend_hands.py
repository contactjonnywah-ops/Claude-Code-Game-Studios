"""The recordings turn a hand by up to half a circle against its forearm, which no arm does: whoever recorded them only saw
the sword. This looks for the way a real arm gets there. The elbow goes round the line from shoulder to fist, the forearm turns
and the wrist bends as far as they do, the hilt lies at a slant in the fist, and where that is not enough the sword gives a
little. Trunk, legs, and the time of everything stay as recorded. Over a whole movement at once, so that nothing jumps.

    godot --headless --path . -s tools/paper-crane-export/moves_raw.gd -- out <folder> hero ronin
    python tools/paper-crane-export/mend_hands.py <folder> assets/common hero ronin      (numpy, scipy)
    godot --headless --path . -s tools/paper-crane-export/moves_raw.gd -- in <folder> hero ronin

It starts from what mend_moves.gd left and from the blades of then: git show eafae8a:assets/common/<figure>_moves.res and .json
"""
import json
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy.sparse import csc_matrix, diags
from scipy.sparse.linalg import splu

# as in addons/living_bodies/living_body.gd
ARM = np.array([.232, -.174, 0.])
ROLL_IN, ROLL_OUT, PALM_UP, PALM_DOWN = 1.48, 1.20, 1.48, 1.31
ULNAR, RADIAL = .60, .35   # radians a wrist bends away from the thumb, the way a sword is held out, and towards it
SLANT = .55                # radians a hilt lies across a fist without anybody minding: from the root of the first finger to the heel of the hand
POINTED = ("e_thrust", "lunge", "e_poke", "e_lance")  # moves that are all about where the point goes: there the hands give, and the blade keeps its way
MANY = 72                  # elbows that are tried all round
# the carried parts that are the sword: HUNG in figure.gd has the others. None: what he carries hangs on both hands, and only his arms are mended
SWORD = {"hero": [*range(57, 68), 94], "ronin": [*range(18, 29), 30], "duelist": [*range(18, 29), 30], "shield": [*range(26, 37), 38], "spear": [*range(18, 26)], "brute": [18, 21, *range(23, 27)], "bow": None, "chain": None}
N = 12                     # numbers a picture has: the sword goes, the sword turns, and elbow, palm and wrist of either arm


def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def dot(a, b): return np.sum(a * b, -1)
def soft(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
def cross(a, b):
    """np.cross, only quicker"""
    a0, a1, a2, b0, b1, b2 = a[..., 0], a[..., 1], a[..., 2], b[..., 0], b[..., 1], b[..., 2]; return np.stack([a1 * b2 - a2 * b1, a2 * b0 - a0 * b2, a0 * b1 - a1 * b0], -1)


def over(x): return np.maximum(x, 0.)


def turn(v, axis, by):
    c, s = np.cos(by)[..., None], np.sin(by)[..., None]
    return v * c + cross(axis, v) * s + axis * dot(axis, v)[..., None] * (1 - c)


def spin(v, w):
    """v turned by the vector w"""
    a = np.sqrt(dot(w, w) + 1e-12); return turn(v, w / a[..., None], a)


def swing(a, b, v):
    """v turned the way a goes to b"""
    c = cross(a, b); return v + cross(c, v) + cross(c, cross(c, v)) / np.maximum(1 + dot(a, b), .02)[..., None]


def frame(x, y): return np.stack([x, y, cross(x, y)], -1)


def turned(rest, d, f):
    """LivingBody.turned: which way a part looks when its own line points along d and its front f"""
    rest = unit(rest); g = unit(np.array([0, 0, 1.]) - rest * rest[2]); return frame(unit(d), unit(f)) @ frame(rest, g).T


def arm(S, H, pole, a, b, by, e):
    """An arm with its elbow `by` further round than `pole`, and what is wrong with it"""
    d = H - S; far = np.linalg.norm(d, axis=-1); l = np.minimum(far, a + b - .002); d = unit(d); pole = unit(pole - d * dot(pole, d)[..., None]); pole = turn(pole, d, by)
    x = (l * l + a * a - b * b) / (2 * l); E = S + d * x[..., None] + pole * np.sqrt(np.maximum(a * a - x * x, 1e-8))[..., None]
    u = unit(E - S); s = unit(S + d * l[..., None] - E); flex = unit(s - u * dot(u, s)[..., None]); c = dot(s, u)[..., None]; front = unit(flex * c - u * dot(s, flex)[..., None])
    # the shoulder, as in LivingBody._shoulder
    out = np.array([1. - 2 * e, 0, 0]); hang = np.broadcast_to(unit(np.array([0, -1., 0]) + out * .02), u.shape); c0 = swing(hang, u, np.broadcast_to([0, 0, 1.], u.shape)); c1 = swing(hang, u, np.broadcast_to(-out, u.shape))
    roll = np.arctan2(dot(flex, c1), dot(flex, c0)); high = soft(.85, .99, u[..., 1]) * .5
    wrong = over(roll - (ROLL_IN + (.45 - ROLL_IN) * soft(0, .45, -u[..., 2]) + high)) + over(-ROLL_OUT - .35 * soft(-.5, .2, u[..., 1]) - high - roll)
    least = np.where(u[..., 2] < -.05, .10, .10 + (-.25 - .65 * over(u[..., 2])) * np.clip((u[..., 2] + .05) * 5, 0, 1))
    return dict(E=E, u=u, s=s, flex=flex, front=front, roll=wrong, across=over(least - u @ out), long=over(far - (a + b - .004)))


def fist(f, palm, side, e):
    thumb = turn(f["front"], f["s"], palm * (1. - 2 * e)); return thumb * np.cos(side)[..., None] + f["s"] * np.sin(side)[..., None]


def angle(a, b): return np.arctan2(np.linalg.norm(cross(a, b) + 1e-9, axis=-1), dot(a, b))


class Clip:
    def __init__(self, rows, blade, loop, free, far, pointed=False):
        """rows: pictures x parts x 3 x 4"""
        self.m = m = len(rows); at = rows[..., 3]; self.loop = loop; self.free = free; self.give, self.tilt = (.14, .07) if pointed else (.06, .22)
        mid = (at[:, 3] + at[:, 4]) / 2; hips = (at[:, 7] + at[:, 8]) / 2; y = unit(mid - hips); x = at[:, 3] - at[:, 4]; x = unit(x - y * dot(x, y)[:, None]); self.g = frame(x, y); self.mid = mid
        home = lambda p: np.einsum("kji,kj->ki", self.g, p - mid)
        self.S = [home(at[:, 3 + e]) for e in (0, 1)]; self.E = [home(at[:, 5 + e]) for e in (0, 1)]; self.H = [home(at[:, 13 + e]) for e in (0, 1)]; self.low = home(hips)
        self.a = [np.linalg.norm(self.E[e] - self.S[e], axis=-1) for e in (0, 1)]; self.b = [np.linalg.norm(self.H[e] - self.E[e], axis=-1) for e in (0, 1)]
        self.pole, self.z, self.held, self.drift = [], [], [], []
        hilt, tip = blade[:, :3], blade[:, 3:]; way = unit(tip - hilt); self.tip = home(tip); self.up = np.einsum("kj,kji->ki", np.broadcast_to([0, 1., 0], mid.shape), self.g)
        for e in (0, 1):
            d = unit(self.H[e] - self.S[e]); p = self.E[e] - self.S[e]; p = unit(p - d * dot(p, d)[:, None]); self.pole.append(p)
            before = swing(d[:-1], d[1:], p[:-1]); self.drift.append(np.r_[0, np.arctan2(dot(cross(before, p[1:]), d[1:]), dot(before, p[1:]))])
            self.z.append(unit(np.einsum("kji,kj->ki", self.g, unit(rows[:, 13 + e, :3, 2]))))
            off = at[:, 13 + e] - hilt; up = dot(off, way); self.held.append((1 - soft(.05, .12, np.linalg.norm(off - way * up[:, None], axis=-1))) * (1 - soft(far, far + .15, np.abs(up))))
        self.held[0] = self.held[0] * self.held[1]
        self.next = np.r_[np.arange(1, m), loop if 0 <= loop < m - 1 else m - 1]

    def hands(self, go, w):
        """Both fists and which way their thumbs should look once the sword has gone by `go` and turned by `w` in the right one"""
        k = self.held[1][:, None] * self.free; go, w = go * k, w * k; HR = self.H[1] + go; l = self.held[0][:, None]
        zs = [spin(self.z[0], w * l), spin(self.z[1], w)]; return [self.H[0] + l * (go + spin(self.H[0] - self.H[1], w) - (self.H[0] - self.H[1])), HR], zs, HR + spin(self.tip - self.H[1], w)

    def wrong(self, e, H, by):
        f = arm(self.S[e], H, self.pole[e], self.a[e], self.b[e], by, e)
        t = np.clip(dot(f["E"], self.low) / dot(self.low, self.low), .05, 1); near = np.linalg.norm(f["E"] - self.low * t[..., None], axis=-1)
        # an elbow that stands out above both shoulder and fist
        return f, [f["roll"] / .05, f["across"] / .03, over(.19 - near) / .02, over(f["E"][..., 1] - np.maximum(self.S[e][..., 1], H[..., 1]) - .03) / .08, f["long"] / .004]

    def start(self, e, calm):
        """Elbow and palm for the sword as recorded: the best way through a table of all there are"""
        grid = (np.arange(MANY) - MANY // 2) * 2 * np.pi / MANY; cost = np.zeros((self.m, MANY)); n = 33; palms = np.linspace(-PALM_UP, PALM_DOWN, n); w = .25 + .75 * self.held[e]; slants = np.zeros((self.m, MANY, n))
        for q, by in enumerate(grid):
            f, bad = self.wrong(e, self.H[e], np.full(self.m, by)); cost[:, q] = sum(np.minimum(b, 40) ** 2 for b in bad) * .15 + by * by * .15
            for j, palm in enumerate(palms): slants[:, q, j] = self.slant(f, np.full(self.m, palm), self.z[e], e)[0]
        cost += (over(slants.min(-1) - SLANT) / .3) ** 2 * w[:, None]; way = self.path(cost, self.drift[e], True, 2 * np.pi / MANY, calm)
        cost = (slants[np.arange(self.m), way] / .25) ** 2 * w[:, None]; palm = palms[self.path(cost, np.zeros(self.m), False, palms[1] - palms[0], calm)]
        full = np.unwrap(grid[way] + np.cumsum(self.drift[e])) - np.cumsum(self.drift[e]); return full, palm

    @staticmethod
    def slant(f, palm, z, e):
        thumb = turn(f["front"], f["s"], palm * (1. - 2 * e)); side = np.arctan2(dot(z, f["s"]), dot(z, thumb)); side = np.clip(side - np.clip(side, -SLANT, SLANT) * .5, -RADIAL, ULNAR); return angle(fist(f, palm, side, e), z), side

    def path(self, cost, drift, round_, step, calm):
        m, n = cost.shape; tie = None
        for _ in range(3 if self.loop >= 0 else 1):
            total = cost[0].copy()
            if tie is not None and self.loop == 0: total = total + 1e6 * (np.arange(n) != tie)
            back = []
            for k in range(1, m):
                mid = int(round(drift[k] / step)); best = np.full(n, np.inf); who = np.arange(n)
                for w in range(-8, 9):
                    a = np.arange(n) + mid + w; ok = np.ones(n, bool) if round_ else (a >= 0) & (a < n); c = np.where(ok, total[a % n], np.inf) + ((mid + w) * step - drift[k]) ** 2 * calm; less = c < best; best[less] = c[less]; who[less] = (a % n)[less]
                total = best + cost[k]; back.append(who)
            if tie is not None: off = np.abs(np.arange(n) - tie); off = np.minimum(off, n - off) if round_ else off; total = total + (off * step) ** 2 * 60
            o = [int(np.argmin(total))]
            for who in back[::-1]: o.append(int(who[o[-1]]))
            o = np.array(o[::-1]); tie = o[min(max(self.loop, 0), m - 1)]
        return o

    def residuals(self, flat):
        v = flat.reshape(self.m, N); H, z, tip = self.hands(v[:, :3] * .1, v[:, 3:6]); o = []; live = self.next != np.arange(self.m)
        step = lambda a: (a[self.next] - a) * (live if a.ndim == 1 else live[:, None])
        bend = lambda a: np.where((live if a.ndim == 1 else live[:, None]), step(a)[self.next] - step(a), 0) * (live[self.next] if a.ndim == 1 else live[self.next][:, None])
        o += [v[:, :3] * .1 / self.give, v[:, 3:6] / self.tilt, step(v[:, :3]) * .1 / .03, step(v[:, 3:6]) / .12, bend(v[:, :3]) * .1 / .02, bend(v[:, 3:6]) / .08]
        for e in (0, 1):
            by, palm, side = v[:, 6 + e * 3], v[:, 7 + e * 3], v[:, 8 + e * 3]; w = .25 + .75 * self.held[e]; f, bad = self.wrong(e, H[e], by); o += bad; off = angle(fist(f, palm, side, e), z[e])
            o += [over(off - SLANT) / .05 * w, off / .6 * w, by / 2.5, palm / 4., side / 2., over(palm - PALM_DOWN) / .02, over(-PALM_UP - palm) / .02, over(side - ULNAR) / .02, over(-RADIAL - side) / .02]
            went = step(by) + np.where(self.next == np.arange(self.m) + 1, self.drift[e][np.minimum(np.arange(self.m) + 1, self.m - 1)], 0)
            o += [went / .20, step(palm) / .18, step(side) / .25, bend(by) / .2, bend(palm) / .2, bend(side) / .2]
        # no deeper into the ground than it was
        o.append(over(dot(self.tip, self.up) - dot(tip, self.up) - over(dot(self.tip + 0, self.up) + self.mid[:, 1] - .03)) / .05)
        return np.concatenate([a.reshape(self.m, -1) for a in o], 1).ravel()

    def solve(self):
        """From a few beginnings, as there is more than one way to hold an arm; the best of them is taken to its end"""
        begun = []; near = None
        for calm in (4, 16, 60, 250):
            v = np.zeros((self.m, N))
            for e in (0, 1):
                by, palm = self.start(e, calm); f, _ = self.wrong(e, self.H[e], by); _, side = self.slant(f, palm, self.z[e], e); v[:, 6 + e * 3] = by; v[:, 7 + e * 3] = palm; v[:, 8 + e * 3] = side
            if near is None:
                # which number moves which: a picture feels itself and the two after it. Numbers nobody shares are tried together
                many = len(self.residuals(v.ravel())) // self.m; near = [sorted({k, int(self.next[k]), int(self.next[self.next[k]])}) for k in range(self.m)]; tint = []
                for q in range(self.m):
                    bad = {tint[o] for group in near if q in group for o in group if o < q}; tint.append(next(t for t in range(99) if t not in bad))
                row, col = [], []
                for k in range(self.m):
                    for q in near[k]: x, y = np.meshgrid(np.arange(k * many, (k + 1) * many), np.arange(q * N, (q + 1) * N), indexing="ij"); row.append(x.ravel()); col.append(y.ravel())
                row, col = np.concatenate(row), np.concatenate(col); tint = np.repeat(tint, N) * N + np.tile(np.arange(N), self.m); self.near = (row, col, tint, tint[col])
            begun.append(self.descend(v.ravel(), 25))
        v = self.descend(min(begun, key=lambda q: q[1])[0], 80)[0].reshape(self.m, N)
        for e in (0, 1): v[:, 7 + e * 3] = np.clip(v[:, 7 + e * 3], -PALM_UP, PALM_DOWN); v[:, 8 + e * 3] = np.clip(v[:, 8 + e * 3], -RADIAL, ULNAR)
        return v

    def descend(self, x, most):
        """Levenberg and Marquardt: a picture only knows the two after it, so every step is cheap"""
        f = self.residuals(x); cost = f @ f; damp = 1e-2
        for _ in range(most):
            row, col, tint, of = self.near; h = 1e-6; D = np.stack([self.residuals(x + h * (tint == t)) - f for t in range(tint.max() + 1)]) / h; J = csc_matrix((D[of, row], (row, col)), shape=(len(f), len(x))); J.eliminate_zeros(); A = (J.T @ J).tocsc(); g = J.T @ f; d = A.diagonal() + 1e-3; done = False
            while damp < 1e6:
                new = x - splu(A + diags(d * damp, format="csc")).solve(g); f2 = self.residuals(new); c = f2 @ f2
                if c < cost: done = cost - c < 2e-4 * cost; x, f, cost = new, f2, c; damp = max(damp * .2, 1e-6); break
                damp *= 5
            else: break
            if done: break
        return x, cost


def mend(job):
    name, rows, blade, loop, sword, far = job; c = Clip(rows, blade, loop, float(sword is not None), far, name in POINTED); v = c.solve(); H, z, tip = c.hands(v[:, :3] * .1, v[:, 3:6]); rows = rows.copy(); say = f"{name:9s}"; world = lambda p: np.einsum("kij,kj->ki", c.g, p) + c.mid
    for e in (1, 0):
        by, palm, side = v[:, 6 + e * 3], v[:, 7 + e * 3], v[:, 8 + e * 3]; f, _ = c.wrong(e, H[e], by); out = 1. - 2 * e; rest = ARM * [out, 1, 1]; along = unit(rest); flat = cross(np.array([0, 0, 1.]), along); off = np.degrees(angle(fist(f, palm, side, e), z[e])); n = len(rows)
        up = c.g @ turned(rest, f["u"], f["flex"]); low = c.g @ turned(rest, f["s"], f["front"]); eye = np.broadcast_to(np.eye(3), (n, 3, 3))
        twist = np.stack([spin(eye[:, i], along[None] * (palm * out)[:, None]) for i in range(3)], -1); tip_ = np.stack([spin(eye[:, i], flat[None] * side[:, None]) for i in range(3)], -1)
        elbow = world(f["E"]); wrist = world(f["E"] + f["s"] * c.b[e][:, None]); new = lambda b, p: np.concatenate([b, p[..., None]], -1)
        rows[:, 3 + e, :, :3] = up
        for q in (5, 11): rows[:, q + e] = new(low, elbow)
        rows[:, 13 + e] = new(low @ twist @ tip_, wrist); grip = c.held[e] > .5
        quick = np.linalg.norm(np.diff(f["E"], axis=0), axis=-1).max(); was = np.linalg.norm(np.diff(c.E[e], axis=0), axis=-1).max()
        say += f" |{'LR'[e]} elbow round {np.degrees(np.abs(by)).max():3.0f}, step {was:.2f}>{quick:.2f} m, palm {np.degrees(palm.min()):3.0f}..{np.degrees(palm.max()):3.0f} step {np.degrees(np.abs(np.diff(palm)).max()):2.0f}, roll over {np.degrees(f['roll'].max()):2.0f}, fist {np.linalg.norm(wrist - world(H[e]), axis=-1).max() * 100:2.0f} cm off" + (f", slant {np.median(off[grip]):2.0f}/{np.percentile(off[grip], 95):2.0f}/{off[grip].max():2.0f}" if grip.any() else "")
    # the sword goes with the fist
    k = c.held[1][:, None] * c.free; go, w = v[:, :3] * .1 * k, v[:, 3:6] * k; say += f" | sword goes {np.median(np.linalg.norm(go, axis=-1)) * 100:2.0f}/{np.linalg.norm(go, axis=-1).max() * 100:2.0f} cm, turns {np.degrees(np.median(np.linalg.norm(w, axis=-1))):2.0f}/{np.degrees(np.linalg.norm(w, axis=-1).max()):2.0f}"
    W = np.einsum("kij,kj->ki", c.g, w); root = world(c.H[1]); to = root + np.einsum("kij,kj->ki", c.g, go); move = lambda p: to + spin(p - root, W)
    for q in sword or []:
        for i in range(3): rows[:, q, :, i] = spin(rows[:, q, :, i], W)
        rows[:, q, :, 3] = move(rows[:, q, :, 3])
    return name, rows, np.concatenate([move(blade[:, :3]), move(blade[:, 3:])], 1), say


def main(folder, book, *figures):
    figures, only = [f for f in figures if "=" not in f], [f[5:] for f in figures if f.startswith("only=")]  # only=e_thrust: just that move
    for who in figures:
        path = f"{book}/{who}.json"; info = json.load(open(path)); slots = info["slots"]; raw = np.fromfile(f"{folder}/{who}.raw", "<f4").reshape(-1, slots, 3, 4).astype(float); jobs = []
        for n, c in info["clips"].items():
            if only and n not in only: continue
            rows = raw[c[0]:c[0] + c[1]]; b = np.array(info["blade"].get(n) or [[0, -9, 0, 0, -9, 1]], float)
            if who in ("spear", "brute", "bow", "chain"): b = np.concatenate([rows[:, 14, :, 3], rows[:, 14, :, 3] + unit(rows[:, 14, :, 2])], 1)  # a shaft, as his right hand holds it
            b = b[np.minimum(np.arange(len(rows)), len(b) - 1)]; jobs.append((n, rows, b, c[3] if len(c) > 3 else -1, SWORD[who], {"spear": 1.2, "brute": 1.2, "hero": .25, "ronin": .25}.get(who, .25)))
        print("==", who, flush=True)
        with ProcessPoolExecutor(6) as pool:
            for n, rows, b, say in pool.map(mend, jobs): raw[info["clips"][n][0]:info["clips"][n][0] + len(rows)] = rows; info["blade"][n] = np.round(b, 3).tolist() if info["blade"].get(n) else []; print(say, flush=True)
        raw.astype("<f4").tofile(f"{folder}/{who}.raw"); json.dump(info, open(path, "w"), separators=(",", ":"))


if __name__ == "__main__": main(*sys.argv[1:])
