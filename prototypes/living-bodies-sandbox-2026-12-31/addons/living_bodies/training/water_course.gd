class_name WaterCourse
extends TrainingCourse
## A lane with water in it, for WaterSense: a puddle, a brook, a pool with every depth, a stream with a current,
## a ford with a shallow and a deep side, and a ledge. `surface` and `flow` are what WaterSense wants to know.

const HALF := 5.0                       ## half the width of this lane
const NONE := -1e6
const DEEP := 2.3                       ## metres of water in the deep places

var levels: Array[Dictionary] = []      ## { from, to, level, flow }

var _reach := HALF


## `only`: names, some with numbers: "tank:depth", "stream:depth:speed", "with:depth:speed" (flows the way he goes), "ledge:height"
func _init(only: Array = [], seed_ := 0) -> void:
	super(seed_, 0.0, ["flat"]); stations = []; boxes = []
	if not only: only = ["flat", "puddle", "brook", "pool", "stream", "ford", "ledge", "flat"]
	var z := 0.0; var prof: Array[Callable] = []; var flat := func(_x: float, _z: float) -> float: return 0.0
	for n: String in only:
		var q := n.split(":"); var a := z; var b := a + 3.0; var f := flat; var deep := float(q[1]) if q.size() > 1 else 0.0; var speed := float(q[2]) if q.size() > 2 else 0.0; var flow := Vector3.ZERO; var level := NONE
		match q[0]:
			"flat": b = a + maxf(deep, 4.0)
			"dry": b = a + 4.0; level = -.5              # water below the floor he walks on
			"puddle": b = a + 2.5; level = 0.0; f = func(_x: float, w: float) -> float: return -.03 * smoothstep(0.0, .3, minf(w - a, b - w))
			"brook": b = a + 4.0; level = 0.0; f = func(_x: float, w: float) -> float: return -.13 * smoothstep(0.0, .6, minf(w - a, b - w))
			"pool":
				b = a + 24.0; level = -.03; f = func(_x: float, w: float) -> float: return -DEEP * smoothstep(0.0, 1.0, minf((w - a) / 9.5, (b - w) / 9.5) * .5) * 2.0 if minf(w - a, b - w) < 9.5 else -DEEP
			"tank", "stream", "with":
				var bank := maxf(deep * 2.2, .3); b = a + bank * 2.0 + 9.0; level = -.02; flow = Vector3(speed, 0, 0) if q[0] == "stream" else Vector3(0, 0, speed)
				if q[0] == "stream": b = a + bank * 2.0 + 5.0
				f = func(_x: float, w: float) -> float: return -deep * smoothstep(0.0, 1.0, minf(w - a, b - w) / bank) + level
			"ford":
				b = a + 11.0; level = -.02; f = func(x: float, w: float) -> float: return -lerpf(1.75, .28, smoothstep(.3, 1.8, x)) * smoothstep(0.0, 2.5, minf(w - a, b - w)) + level
			"ledge":
				var low := deep if deep else .25; b = a + 8.0; level = -low; f = func(_x: float, w: float) -> float: return -low - DEEP if w > a + 1.5 and w < b - 1.0 else 0.0
		stations.append({ name = q[0], from = a, to = b }); prof.append(f); levels.append({ from = a, to = b, level = level, flow = flow }); z = b
	long = z; _nx = int(_reach * 2 / CELL) + 1; _nz = int((long + 4.0) / CELL) + 1; _h = PackedFloat32Array(); _h.resize(_nx * _nz)
	for s in stations.size():
		if stations[s].name in ["flat", "dry"]: continue
		for j in range(int((stations[s].from + 2.0) / CELL), mini(_nz, int((stations[s].to + 2.0) / CELL) + 1)):
			for i in _nx: _h[j * _nx + i] = prof[s].call(i * CELL - _reach, j * CELL - 2.0)


func ground(x: float, z: float) -> float:
	var a := clampf((x + _reach) / CELL, 0.0, _nx - 1.001); var b := clampf((z + 2.0) / CELL, 0.0, _nz - 1.001)
	var i := int(a); var j := int(b); a -= i; b -= j; var n := j * _nx + i
	return lerpf(lerpf(_h[n], _h[n + 1], a), lerpf(_h[n + _nx], _h[n + _nx + 1], a), b)


func wall(x: float, _z: float) -> float: return minf(_reach + .4 - absf(x), 9.0)


## How high the water stands there; far below the ground where there is none
func surface(_x: float, z: float) -> float:
	for q in levels: if z >= q.from and z < q.to: return q.level
	return NONE


## How fast the water goes there. Slower near the banks
func flow(_x: float, z: float) -> Vector3:
	for q in levels: if z >= q.from and z < q.to: return q.flow * smoothstep(0.0, 1.2, minf(z - q.from, q.to - z))
	return Vector3.ZERO
