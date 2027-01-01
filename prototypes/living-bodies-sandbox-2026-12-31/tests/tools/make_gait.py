# PROTOTYPE - NOT FOR PRODUCTION
# people.json (joint angles of people) -> the parts of gait.json that place hips and feet. Run: python3 -I tests/tools/make_gait.py
import json, math, pathlib
D = pathlib.Path(__file__).resolve().parents[2] / "addons/living_bodies"
P = json.load(open(D / "people.json")); G = json.load(open(D / "gait.json")); L = .43; SOLE = .10
def at(a, q):  # smooth through 20 values that go round
    q = q % 1 * 20; i = int(q); t = q - i; p = [a[(i + k) % 20] for k in (-1, 0, 1, 2)]
    return p[1] + .5 * t * (p[2] - p[0] + t * (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3] + t * (3 * (p[1] - p[2]) + p[3] - p[0])))
def off(f): return ((1 - math.cos(f)) * .13, math.sin(-f) * .13) if f < 0 else (0, math.sin(f) * .05)
HIPS = {"walk": [.920, .927, .934, .942, .949, .951, .949, .944, .937, .928],
        "run": [.925, .897, .883, .877, .886, .908, .935, .957, .967, .955]}
def hips(how, q):
    a = HIPS[how]; q = q % .5 * 20; i = int(q); t = q - i; return a[i % 10] * (1 - t) + a[(i + 1) % 10] * t
for how in HIPS:
    p = P[how]; T = 2 / (G["numbers"]["steps"] + G["numbers"]["steps_more"] * p["speed"]) if how == "walk" else 2 / (G["numbers"]["run_steps"] + .24)
    def foot(q):
        th, kn, fo = (math.radians(at(p[k], q)) for k in ("thigh", "knee", "foot")); dx, dy = off(fo)
        return L * math.sin(th) + L * math.sin(th - kn) - dx, hips(how, q) - L * math.cos(th) - L * math.cos(th - kn) - SOLE - dy
    a = p["off"] + .005 if how == "walk" else .5; go = [foot(a + (1 - a) * k / 20 - 1e-6)[0] + p["speed"] * T * (1 - a) * k / 20 for k in range(21)]
    G[how]["go"] = [round((x - go[0]) / (go[-1] - go[0]), 3) for x in go]
    G[how]["lift"] = [round(max(0, foot(k / 20)[1]) * 100, 1) if k / 20 > p["off"] else 0 for k in range(20)]
    G[how]["back"] = [round(foot(k / 20)[0], 3) for k in range(20)]
    G[how]["foot"] = [round(x * (.85 if how == "run" and x < 0 else 1), 1) for x in p["foot"]]
    if how == "run": G[how]["lift"] = [round(x * .94, 1) for x in G[how]["lift"]] # recorded at 3.6 m/s, he runs at 3
    G[how]["arm"] = [round(x * (1 if how == "walk" else .85), 1) for x in p["arm"]] # recorded at 3.6 m/s, he runs at 3
    G[how]["elbow"] = p["elbow"]
    G[how]["hips"] = [round(x, 4) for x in HIPS[how]]
    print(how, G[how]["go"], G[how]["lift"], G[how]["back"], sep="\n  ")
json.dump(G, open(D / "gait.json", "w"), indent=1)
