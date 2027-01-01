class_name TrainingCourse
extends RefCounted
## The floor and walls of the training room: one long lane with a station every few metres. Pure numbers, so that
## it runs without a picture. The same `seed_` gives the same course; 0 is the one the room shows.

const WIDE := 3.0                       ## half the width of the lane
const CELL := .05                       ## metres between two heights
const STATIONS: Array[String] = ["flat", "ramp", "stairs", "rubble", "hurdles", "side", "ditch", "pillars", "ledge", "trip", "ice", "waves"]

var long := 0.0                         ## metres from the first station to the end
var stations: Array[Dictionary] = []    ## { name, from, to }
var boxes: Array[Array] = []            ## what stands there, to draw: [middle, size, unseen]
var posts: Array[Vector3] = []          ## pillars: x, radius, z
var hidden: Array[Vector2] = []         ## bars nobody sees coming: from z to z
var ice: Array[Vector2] = []            ## where it is slippery: from z to z
var gaps: Array[Vector3] = []           ## ditches: from z, to z, how deep

var _h := PackedFloat32Array()
var _nx := 0
var _nz := 0


## `only`: these stations in this order; else all of them, shuffled unless `seed_` is 0. `hard`: 0 to 1
func _init(seed_ := 0, hard := .6, only: Array = []) -> void:
	var r := RandomNumberGenerator.new(); r.seed = seed_ + 77
	var list: Array = only.duplicate() if only else STATIONS.duplicate()
	if not only and seed_: for k in range(list.size() - 1, 1, -1): var j := r.randi_range(1, k); var was: String = list[k]; list[k] = list[j]; list[j] = was
	var z := 0.0; var prof: Array[Callable] = []; var y := 0.0
	for n: String in list:
		var a := z + 1.5; var b := a; var f := func(_x: float, _z: float) -> float: return 0.0
		var k := hard if seed_ == 0 else hard * r.randf_range(.6, 1.15)
		match n:
			"flat": b = a + 4.0
			"ramp":
				var up := deg_to_rad(8.0 + 14.0 * k); var top := .9; var l1 := top / tan(up); var l2 := top / tan(up * 1.25); b = a + l1 + 1.2 + l2
				f = func(_x: float, q: float) -> float: return clampf(minf((q - a) / l1, (b - q) / l2), 0.0, 1.0) * top
			"stairs":
				var rise := .10 + .09 * k; b = a + 10 * .32 + 1.0
				f = func(_x: float, q: float) -> float: return rise * minf(floorf((q - a) / .32) + 1.0, floorf((b - q) / .32) + 1.0) if minf(floorf((q - a) / .32), floorf((b - q) / .32)) < 5 else rise * 5.0
			"rubble":
				b = a + 5.0; var lumps: Array[Vector4] = []
				for q in 150: lumps.append(Vector4(r.randf_range(-WIDE, WIDE), r.randf_range(a + .2, b - .2), r.randf_range(.12, .35), r.randf_range(.02, .05 + .08 * k)))
				f = func(x: float, q: float) -> float:
					var o := 0.0
					for l in lumps: var d := 1.0 - (Vector2(x - l.x, q - l.y).length_squared() / (l.z * l.z)); if d > 0.0: o = maxf(o, l.w * sqrt(d))
					return o
			"hurdles", "trip":
				var tall := (.16 + .20 * k) if n == "hurdles" else (.08 + .10 * k); var bars: Array[float] = []
				for q in 3: bars.append(a + .8 + q * 1.9 + r.randf_range(-.2, .2)); boxes.append([Vector3(0, tall * .5, bars[-1]), Vector3(WIDE * 2, tall, .1), n == "trip"]); if n == "trip": hidden.append(Vector2(bars[-1] - .15, bars[-1] + .15))
				b = bars[-1] + 1.2
				f = func(_x: float, q: float) -> float:
					for u in bars: if absf(q - u) < .06: return tall
					return 0.0
			"side":
				b = a + 8.0; var lean := tan(deg_to_rad(6.0 + 14.0 * k)) * (1.0 if r.randf() < .5 else -1.0)
				f = func(x: float, q: float) -> float: return (x * lean + absf(lean) * WIDE) * smoothstep(0.0, 2.8, minf(q - a, b - q))
			"ditch":
				var w := .45 + .45 * k; var deep := .25 + .35 * k; b = a + 2.0 + w; gaps.append(Vector3(a + 1.0, a + 1.0 + w, deep))
				f = func(_x: float, q: float) -> float: return -deep if q > a + 1.0 and q < a + 1.0 + w else 0.0
			"pillars":
				b = a + 5.0
				for q in 4: posts.append(Vector3((-.35 if q % 2 else .35) + r.randf_range(-.1, .1), .22, a + .7 + q * 1.2))
			"ledge":
				var tall := .25 + .35 * k; b = a + 5.0
				f = func(_x: float, q: float) -> float: return tall * clampf((q - a) / 2.2, 0.0, 1.0) if q < a + 3.4 else 0.0
			"ice": b = a + 3.0; ice.append(Vector2(a, b))
			"waves":
				b = a + 5.0; var tall := .06 + .10 * k
				f = func(x: float, q: float) -> float: return tall * (1.0 - cos((q - a) * TAU / 1.25)) * .5 * (1.0 + .4 * sin(x * 2.0)) * smoothstep(0.0, .4, minf(q - a, b - q))
		stations.append({ name = n, from = a, to = b }); prof.append(f); z = b
	long = z + 1.5; _nx = int(WIDE * 2 / CELL) + 1; _nz = int((long + 4.0) / CELL) + 1; _h.resize(_nx * _nz)
	for s in stations.size():
		if stations[s].name in ["flat", "pillars", "ice"]: continue
		for j in range(int((stations[s].from + 2.0) / CELL), mini(_nz, int((stations[s].to + 2.0) / CELL) + 2)):
			for i in _nx: _h[j * _nx + i] = prof[s].call(i * CELL - WIDE, j * CELL - 2.0)


## How high the ground is there
func ground(x: float, z: float) -> float:
	var a := clampf((x + WIDE) / CELL, 0.0, _nx - 1.001); var b := clampf((z + 2.0) / CELL, 0.0, _nz - 1.001)
	var i := int(a); var j := int(b); a -= i; b -= j; var n := j * _nx + i
	return lerpf(lerpf(_h[n], _h[n + 1], a), lerpf(_h[n + _nx], _h[n + _nx + 1], a), b)


## Metres to the nearest wall or pillar
func wall(x: float, z: float) -> float:
	var d := minf(WIDE + .4 - absf(x), 9.0)
	for p in posts: if absf(p.z - z) < 2.0: d = minf(d, Vector2(x - p.x, z - p.z).length() - p.y)
	return d


## How well a foot holds there: 1 is dry ground
func hold(_x: float, z: float) -> float:
	for q in ice: if z > q.x and z < q.y: return .22
	return 1.0


## Whether he can see what lies at this z
func seen(z: float) -> bool:
	for q in hidden: if z > q.x and z < q.y: return false
	return true


## The name of the station at this z
func at(z: float) -> String:
	for s in stations: if z >= s.from - .75 and z < s.to + .75: return s.name
	return "end"
