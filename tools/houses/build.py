#!/usr/bin/env python3
"""House builder: turns the short plans in tools/houses/plans.py into data/houses/<id>.json.

Each plan lists rooms per floor (rects that tile a rectangle), the doors between them and the
furniture kit for each room. This script works out the walls (with door gaps), the stairs (from
the hall up to the landing), the front door, the garden and where furniture goes, keeping
doorways and stairs clear. It also places each victim's routine spots and clues by room
(tools/houses/plans.py VICTIMS) and rewrites data/victims/<id>.json.

Run from the repo root:  python3 tools/houses/build.py
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from plans import CONTRACT_HOUSES, HOUSES, VICTIMS  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
GAP = 1.0          # doorway width, m
STAIR_X = 0.55     # stairs run up the hall's west wall
STAIR_RUN = 3.2
CLEAR = 0.85       # furniture keeps this far from a doorway's centre, along and into the room

AFFORDS = {
    'armchair': ['levitate'], 'table': ['levitate'], 'desk': ['levitate'], 'bed': ['levitate'],
    'chair': ['nudge', 'levitate'], 'tv': ['appliance'], 'radio': ['appliance', 'nudge', 'throw'],
    'counter': ['slam'], 'fridge': ['slam'], 'wardrobe': ['slam'], 'nightstand': ['slam'], 'bookcase': ['slam'],
    'sideboard': ['slam'], 'cabinet': ['slam'], 'plant': ['nudge', 'throw'], 'vase': ['nudge', 'throw'],
    'kettle': ['nudge', 'throw', 'appliance'], 'cup': ['nudge', 'throw'], 'book': ['nudge', 'throw'],
    'toy': ['nudge', 'throw', 'appliance'], 'lamp': ['nudge', 'appliance'], 'organ': ['appliance'],
    'piano': ['appliance'], 'clock': ['appliance'], 'computer': ['appliance'], 'speaker': ['appliance'],
    'telescope': ['nudge', 'levitate'], 'lens': ['appliance'], 'stove': ['appliance', 'slam'],
    'bunk': ['levitate'], 'mirror': [], 'frame': ['nudge', 'throw'],
}


def rot_size(w, d, rot):
    return (d, w) if rot % 180 == 90 else (w, d)


def footprint(f):
    x, z, w, d = f['at'][:4]
    w, d = rot_size(w, d, f.get('rot', 0))
    return (x - w / 2, z - d / 2, x + w / 2, z + d / 2)


def overlap(a, b, pad=0.0):
    return a[0] < b[2] + pad and b[0] < a[2] + pad and a[1] < b[3] + pad and b[1] < a[3] + pad


# ---- Furniture kits: each returns pieces placed against the room's walls -----------------------
# A piece: (kind, wall, along, size(w,d,h), colour, extra). wall is N/S/E/W/C (centre); along is
# 0..1 along that wall (west to east for N/S, north to south for E/W). Against a wall the piece
# faces into the room. C pieces take along as (fx, fz) fractions of the room.

def place(r, kind, wall, along, size, color, **extra):
    x0, z0, w, d = r
    pw, pd, ph = size
    inset = extra.pop('inset', 0.05)
    if wall == 'N':
        rot, x, z = 0, x0 + along * w, z0 + pd / 2 + inset
    elif wall == 'S':
        rot, x, z = 180, x0 + along * w, z0 + d - pd / 2 - inset
    elif wall == 'W':
        rot, x, z = 90, x0 + pd / 2 + inset, z0 + along * d
    elif wall == 'E':
        rot, x, z = 270, x0 + w - pd / 2 - inset, z0 + along * d
    else:
        fx, fz = along
        rot, x, z = extra.pop('rot', 0), x0 + fx * w, z0 + fz * d
    rot = extra.pop('turn', rot)
    f = {'kind': kind, 'at': [round(x, 2), round(z, 2), pw, pd, ph], 'color': color}
    if rot:
        f['rot'] = rot
    if 'y' in extra:
        f['y'] = extra.pop('y')
    aff = extra.pop('affords', AFFORDS.get(kind))
    if aff:
        f['affords'] = aff
    f.update(extra)
    # keep the piece inside the room
    fx0, fz0, fx1, fz1 = footprint(f)
    dx = max(0, x0 + 0.05 - fx0) - max(0, fx1 - (x0 + w - 0.05))
    dz = max(0, z0 + 0.05 - fz0) - max(0, fz1 - (z0 + d - 0.05))
    f['at'][0] = round(f['at'][0] + dx, 2)
    f['at'][1] = round(f['at'][1] + dz, 2)
    return f


def kit(kind, r, c):
    """The furniture and named spots for a room type. c: the plan's colours for this room."""
    x0, z0, w, d = r
    cx, cz = x0 + w / 2, z0 + d / 2
    wood, fab = c.get('wood', '#6b4426'), c.get('fabric', '#5b6e8c')
    P = []
    spots = {'centre': [round(cx, 2), round(cz, 2)]}

    def add(*a, **k):
        P.append(place(r, *a, **k))
        return P[-1]

    if kind == 'living':
        sw = min(3.0, w - 2.0)
        sofa = add('sofa', 'N', 0.5, (sw, 0.9, 0.85), fab)
        add('rug', 'C', (0.5, 0.48), (min(3.2, w - 1.5), min(2.2, d - 2.5), 0.02), c.get('rug', '#8c3b3b'))
        add('table', 'C', (0.5, 0.48), (1.2, 0.6, 0.45), wood)
        add('vase', 'C', (0.47, 0.48), (0.18, 0.18, 0.35), '#3f8f8a', y=0.45)
        add('tv', 'S', 0.5, (1.5, 0.45, 1.1), '#3d2b1f')
        arm = add('armchair', 'E', 0.35, (0.9, 0.9, 0.85), c.get('accent', '#8a6b3d'), inset=0.35)
        add('plant', 'C', (0.06, 0.08), (0.5, 0.5, 1.2), '#3f7a3a')
        spots['sofa'] = [sofa['at'][0], round(sofa['at'][1] + 0.6, 2)]
        spots['armchair'] = [round(arm['at'][0] - 0.6, 2), arm['at'][1]]
    elif kind == 'kitchen':
        cw = max(1.6, w - 1.6)
        cnt = add('counter', 'N', (cw / 2 + 0.1) / w, (cw, 0.65, 0.92), c.get('counter', '#f2efe8'))
        add('fridge', 'N', 1 - 0.45 / w, (0.75, 0.7, 1.9), '#dfe3e6')
        tab = add('table', 'C', (0.5, 0.62), (1.4, 0.9, 0.76), wood)
        add('chair', 'C', (0.5, 0.62), (0.45, 0.45, 0.9), wood, rot=90, at_dx=-1.05)
        add('chair', 'C', (0.5, 0.62), (0.45, 0.45, 0.9), wood, rot=270, at_dx=1.05)
        add('kettle', 'N', (cw * 0.75) / w, (0.22, 0.18, 0.25), '#c0392b', y=0.92, inset=0.2)
        spots['counter'] = [cnt['at'][0], round(cnt['at'][1] + 0.65, 2)]
        spots['table'] = [round(tab['at'][0] - 0.75, 2), tab['at'][1]]
    elif kind == 'dining':
        tab = add('table', 'C', (0.5, 0.5), (min(2.6, w - 2.4), 1.0, 0.76), wood)
        n = 2 if w < 6 else 3
        for i in range(n):
            fx = 0.5 + (i - (n - 1) / 2) * 0.8 / w
            add('chair', 'C', (fx, 0.5), (0.45, 0.45, 0.9), wood, at_dz=-0.75)
            add('chair', 'C', (fx, 0.5), (0.45, 0.45, 0.9), wood, rot=180, at_dz=0.75)
        add('sideboard', 'N', 0.5, (1.8, 0.5, 0.9), wood)
        add('vase', 'C', (0.5, 0.5), (0.2, 0.2, 0.4), '#c9a04a', y=0.76)
        spots['table'] = [tab['at'][0], round(tab['at'][1] - 0.75, 2)]
    elif kind == 'hall':
        add('rug', 'C', (0.6, 0.5), (min(1.6, w - 1.6), min(2.4, d - 1.2), 0.02), c.get('rug', '#6b3b3b'))
        add('plant', 'E', 0.15, (0.5, 0.5, 1.2), '#3f7a3a')
        add('clock', 'N', 0.8, (0.5, 0.35, 1.9), wood)
    elif kind == 'landing':
        add('rug', 'C', (0.55, 0.5), (min(2.4, w - 2), min(1.6, d - 1.4), 0.02), c.get('rug', '#5a4a6a'))
        add('plant', 'E', 0.5, (0.45, 0.45, 1.1), '#3f7a3a')
    elif kind == 'bathroom':
        b = add('bath', 'S', 1 - 1.2 / w, (2.0, 0.85, 0.6), '#f7f7f5')
        add('counter', 'N', 0.5, (1.1, 0.5, 0.85), '#f7f7f5', affords=['slam'])
        add('cup', 'N', 0.5, (0.1, 0.1, 0.14), '#e8c547', y=0.85, inset=0.2)
        spots['bath'] = [b['at'][0], b['at'][1]]
        spots['sink'] = [round(r[0] + w / 2, 2), round(r[1] + 1.0, 2)]
    elif kind in ('bedroom', 'single'):
        double = kind == 'bedroom'
        bed = add('bed', 'N', 0.5 if double else 0.3, (1.8, 2.2, 0.55) if double else (1.1, 2.1, 0.5), c.get('bed', '#e8e0d0'))
        add('nightstand', 'N', 0.5 - 1.3 / w if double else 0.3 + 0.9 / w, (0.5, 0.45, 0.55), wood)
        if double:
            add('nightstand', 'N', 0.5 + 1.3 / w, (0.5, 0.45, 0.55), wood)
            add('rug', 'C', (0.5, 0.62), (min(2.4, w - 2), 1.4, 0.02), c.get('rug', '#5a6f8f'))
        add('wardrobe', 'E', 0.7, (1.4, 0.6, 2.0), wood)
        if not double:
            dk = add('desk', 'S', 0.35, (1.2, 0.6, 0.75), wood)
            add('chair', 'S', 0.35, (0.45, 0.45, 0.9), '#4a4a52', inset=0.75, turn=0)
            spots['desk'] = [dk['at'][0], round(dk['at'][1] - 0.7, 2)]
        add('book', 'N', 0.5 - 1.3 / w if double else 0.3 + 0.9 / w, (0.25, 0.18, 0.06), '#2e5e8c', y=0.55, inset=0.15)
        spots['bed'] = [bed['at'][0], round(bed['at'][1] + 0.3, 2)]
        spots['bedL'] = [round(bed['at'][0] - 0.45, 2), round(bed['at'][1] + 0.3, 2)]
        spots['bedR'] = [round(bed['at'][0] + 0.45, 2), round(bed['at'][1] + 0.3, 2)]
        spots['bedside'] = [bed['at'][0], round(bed['at'][1] + 1.6, 2)]
    elif kind == 'study':
        dk = add('desk', 'N', 0.35, (1.4, 0.7, 0.75), wood)
        add('chair', 'N', 0.35, (0.45, 0.45, 0.9), '#4a3a2a', inset=0.8, turn=180)
        add('bookcase', 'W', 0.5, (1.8, 0.4, 2.0), wood)
        arm = add('armchair', 'S', 0.7, (0.9, 0.9, 0.85), c.get('accent', '#6b2a2a'), inset=0.3)
        add('lamp', 'S', 0.88, (0.35, 0.35, 1.5), '#d8c08a')
        add('book', 'N', 0.35, (0.25, 0.18, 0.06), '#7a2a2a', y=0.75, inset=0.25)
        spots['desk'] = [dk['at'][0], round(dk['at'][1] + 0.85, 2)]
        spots['armchair'] = [arm['at'][0], round(arm['at'][1] - 0.6, 2)]
    for extra in c.get('extras', []):
        P.append(place(r, *extra[:5], **(extra[5] if len(extra) > 5 else {})))
    for sname, (fx, fz) in c.get('spots', {}).items():
        spots[sname] = [round(x0 + fx * w, 2), round(z0 + fz * d, 2)]
    # relative nudges (chairs beside tables)
    for f in P:
        dx, dz = f.pop('at_dx', 0), f.pop('at_dz', 0)
        f['at'][0] = round(f['at'][0] + dx, 2)
        f['at'][1] = round(f['at'][1] + dz, 2)
    return P, spots


# ---- Walls, doors and stairs -------------------------------------------------------------------

def shared(a, b):
    """The edge two rects share: ('x', c, s, e) for a vertical edge at x = c, ('z', ...) else."""
    ax0, az0, aw, ad = a
    bx0, bz0, bw, bd = b
    ax1, az1, bx1, bz1 = ax0 + aw, az0 + ad, bx0 + bw, bz0 + bd
    for c in ({ax1} & {bx0}) | ({ax0} & {bx1}):
        s, e = max(az0, bz0), min(az1, bz1)
        if e - s > 0.01:
            return ('x', c, s, e)
    for c in ({az1} & {bz0}) | ({az0} & {bz1}):
        s, e = max(ax0, bx0), min(ax1, bx1)
        if e - s > 0.01:
            return ('z', c, s, e)
    return None


def segs(axis, c, s, e, gaps):
    out, cur = [], s
    for g0, g1 in sorted(gaps):
        if g0 > cur + 0.01:
            out.append((cur, g0))
        cur = max(cur, g1)
    if e > cur + 0.01:
        out.append((cur, e))
    return [[c, a, c, b] if axis == 'x' else [a, c, b, c] for a, b in out]


def build(plan):
    floors = plan['floors']
    rooms = {r[0]: (fi, r) for fi, fl in enumerate(floors) for r in fl['rooms']}
    W = max(r[2][0] + r[2][2] for fl in floors for r in fl['rooms'])
    D = max(r[2][1] + r[2][3] for fl in floors for r in fl['rooms'])
    for fi, fl in enumerate(floors):
        area = sum(r[2][2] * r[2][3] for r in fl['rooms'])
        assert abs(area - W * D) < 0.01, f"{plan['id']} floor {fi}: rooms cover {area} of {W * D}"
    hall = rooms[plan['hall']][1][2]
    landing = rooms[plan['landing']][1][2]
    assert hall[0] == 0 and hall[1] + hall[3] == D, f"{plan['id']}: the hall must sit in the south-west corner"
    bottom, top = D - 0.4, D - 0.4 - STAIR_RUN
    assert landing[0] == 0 and landing[1] <= top - 0.2 and landing[1] + landing[3] >= bottom + 0.2, f"{plan['id']}: landing must cover the stairs"
    front_x = plan.get('front_x', min(hall[2] - 1.0, 2.0))
    doors, gaps = [], {}
    for spec in plan['doors']:
        a, b = spec[0], spec[1]
        fa, ra = rooms[a]
        fb, rb = rooms[b]
        assert fa == fb, f'{a}/{b} on different floors'
        sh = shared(ra[2], rb[2])
        assert sh, f"{plan['id']}: {a} and {b} share no wall"
        axis, c, s, e = sh
        frac = spec[2] if len(spec) > 2 else 0.5
        m = min(max(s + frac * (e - s), s + 0.7), e - 0.7)
        gaps.setdefault((fa, axis, c), []).append((m - GAP / 2, m + GAP / 2))
        doors.append({'a': a, 'b': b, 'at': [round(c, 2), round(m, 2)] if axis == 'x' else [round(m, 2), round(c, 2)], 'floor': fa})
    out_floors = []
    for fi, fl in enumerate(floors):
        walls = []
        # outside walls, with the front door on the ground floor
        south_gaps = [(front_x - GAP / 2, front_x + GAP / 2)] if fi == 0 else []
        walls += segs('z', 0, 0, W, [])
        walls += segs('x', W, 0, D, [])
        walls += segs('z', D, 0, W, south_gaps)
        walls += segs('x', 0, 0, D, [])
        rs = fl['rooms']
        for i in range(len(rs)):
            for j in range(i + 1, len(rs)):
                sh = shared(rs[i][2], rs[j][2])
                if not sh:
                    continue
                axis, c, s, e = sh
                walls += segs(axis, c, s, e, [g for g in gaps.get((fi, axis, c), []) if g[1] > s and g[0] < e])
        furniture, spots = [], {}
        clear = [(d_['at'], d_) for d_ in doors if d_['floor'] == fi]
        keep = []
        for (x, z), _ in clear:
            keep.append((x - CLEAR, z - CLEAR, x + CLEAR, z + CLEAR))
        keep.append((0, top - 0.5, 1.3, D))  # stairs and their foot (ground) / stairwell and top (upstairs)
        if fi == 0:
            keep.append((front_x - CLEAR, D - 1.3, front_x + CLEAR, D))
        for name, kind, rect, look in rs:
            pieces, sp = kit(kind, rect, look)
            spots[name] = sp
            for f in pieces:
                if f['at'][4] < 0.05:
                    furniture.append(f)
                    continue
                box = footprint(f)
                if any(overlap(box, k) for k in keep):
                    moved = False
                    for step in [0.3 * k for k in range(1, 12)]:
                        for dx, dz in ((step, 0), (-step, 0), (0, step), (0, -step)):
                            nb = (box[0] + dx, box[1] + dz, box[2] + dx, box[3] + dz)
                            inside = nb[0] >= rect[0] + 0.04 and nb[2] <= rect[0] + rect[2] - 0.04 and nb[1] >= rect[1] + 0.04 and nb[3] <= rect[1] + rect[3] - 0.04
                            if inside and not any(overlap(nb, k) for k in keep) and not any(overlap(nb, footprint(g)) for g in furniture if g['at'][4] > 0.05 and 'y' not in g and 'y' not in f):
                                f['at'][0] = round(f['at'][0] + dx, 2)
                                f['at'][1] = round(f['at'][1] + dz, 2)
                                moved = True
                                break
                        if moved:
                            break
                    if not moved:
                        if f['kind'] in look.get('must', ['bed', 'sofa', 'counter', 'bath']):
                            raise SystemExit(f"{plan['id']}: can't fit {f['kind']} in {name} clear of the doors")
                        continue
                furniture.append(f)
        out_floors.append({'name': fl['name'], 'rooms': [{'name': n, 'rect': list(r), 'floor': l.get('floor', 'wood'), 'floorColor': l.get('floorColor', '#8a6238'), 'wallColor': l.get('wallColor', '#e6dcc0')} for n, _, r, l in rs], 'walls': [[round(v, 2) for v in w_] for w_ in walls], 'furniture': furniture, '_spots': spots})
    door_list = [{k: v for k, v in d_.items() if k != 'floor'} for d_ in doors]
    door_list.append({'a': plan['hall'], 'b': plan['landing'], 'at': [STAIR_X, round(bottom - 0.2, 2)], 'to': [STAIR_X, round(top + 0.2, 2)]})
    house = {
        '_comment': plan['comment'] + ' Built by tools/houses/build.py from tools/houses/plans.py: edit the plan, not this file.',
        'wallHeight': 2.6, 'wallThickness': 0.15, 'floorHeight': 3,
        'exteriorColor': plan.get('exterior', '#d8cdb4'), 'wallCapColor': plan.get('cap', '#3a3430'),
        'lampColor': plan.get('lamp', '#ffd9a0'), 'lampIntensity': plan.get('lampIntensity', 6),
        'garden': {'path': [front_x, D + 3, 1.4, 6],
                   'trees': plan.get('trees', [[-3, 1, 1.3], [W + 2.5, 2, 1.4], [W + 3, D - 2, 1.1], [-2.5, D - 1, 1.2], [W * 0.7, D + 2.5, 1.0]]),
                   'hedges': plan.get('hedges', [[front_x + 5, D + 1.2, min(7, W - front_x - 3), 0.6, 0.8]])},
        'floors': out_floors,
        'doors': door_list,
        'stairs': {'from': [STAIR_X, round(bottom, 2)], 'to': [STAIR_X, round(top, 2)], 'width': 0.9, 'steps': 12},
        'frontDoor': {'at': [front_x, D], 'width': 1, 'height': 2.1, 'color': plan.get('door', '#5a3a24')},
        'exit': {'room': plan['hall'], 'door': [front_x, round(D - 0.5, 2)], 'outside': [front_x, D + 3]},
    }
    return house


def clue_at(house, floor_i, room, on, size, idx):
    """Where a clue sits: on top of a piece of furniture of that kind in the room, else on the floor."""
    fl = house['floors'][floor_i]
    r = next(x['rect'] for x in fl['rooms'] if x['name'] == room)
    w, d, h = size
    if on == 'wall':
        return [round(r[0] + r[2] * 0.5 + 0.3 * idx, 2), round(r[1] + 0.05, 2), 0.8, 0.05, 0.6], 1.4
    for f in fl['furniture']:
        fx0, fz0, fx1, fz1 = footprint(f)
        if f['kind'] == on and r[0] <= f['at'][0] <= r[0] + r[2] and r[1] <= f['at'][1] <= r[1] + r[3]:
            return [round(f['at'][0] + (0.15 * idx - 0.15), 2), round(f['at'][1], 2), w, d, h], round(f.get('y', 0) + f['at'][4], 2)
    # the floor: a corner of the room not taken by furniture
    for fx, fz in ((0.12, 0.85), (0.88, 0.85), (0.88, 0.15), (0.12, 0.15), (0.5, 0.85)):
        x, z = r[0] + r[2] * fx, r[1] + r[3] * fz
        box = (x - w / 2, z - d / 2, x + w / 2, z + d / 2)
        if not any(overlap(box, footprint(f), 0.15) for f in fl['furniture'] if f['at'][4] > 0.05):
            return [round(x, 2), round(z, 2), w, d, h], 0.01
    raise SystemExit(f'no room for a clue in {room}')


def main():
    built = {}
    for plan in HOUSES:
        h = build(plan)
        built[plan['id']] = h
    for vid, v in VICTIMS.items():
        h = built[v['house']]
        floor_of = {r['name']: i for i, fl in enumerate(h['floors']) for r in fl['rooms']}
        spots = {n: s for fl in h['floors'] for n, s in fl['_spots'].items()}
        path = os.path.join(ROOT, 'data', 'victims', f'{vid}.json')
        data = json.load(open(path))
        routine = []
        for time, activity, room, spot in v['routine']:
            assert room in spots, f'{vid}: no room {room} in {v["house"]}'
            assert spot in spots[room], f'{vid}: no spot {spot} in {room} ({list(spots[room])})'
            routine.append({'time': time, 'activity': activity, 'room': room, 'spot': spots[room][spot]})
        data['routine'] = routine
        data['start'] = {'room': routine[0]['room'], 'spot': routine[0]['spot']}
        for i, (room, on) in enumerate(v['clues']):
            c = data['clues'][i]
            fi = floor_of[room]
            c['at'], c['y'] = clue_at(h, fi, room, on, c['at'][2:5], i)
            c['floor'] = fi
        open(path, 'w').write(json.dumps(data, indent=2, ensure_ascii=False) + '\n')
    for hid, h in built.items():
        for fl in h['floors']:
            fl.pop('_spots')
        open(os.path.join(ROOT, 'data', 'houses', f'{hid}.json'), 'w').write(json.dumps(h, indent=1, ensure_ascii=False) + '\n')
    for cid, hid in CONTRACT_HOUSES.items():
        path = os.path.join(ROOT, 'data', 'contracts', f'{cid}.json')
        c = json.load(open(path))
        c['house'] = hid
        open(path, 'w').write(json.dumps(c, indent=2, ensure_ascii=False) + '\n')
    print(f'built {len(built)} houses, placed {len(VICTIMS)} victims')


if __name__ == '__main__':
    main()
