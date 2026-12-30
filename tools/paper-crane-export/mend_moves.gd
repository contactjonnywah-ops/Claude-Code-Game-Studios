extends SceneTree
## The recordings throw the free hand onto the hilt, or off it, from one picture to the next, and let the arms spin about their
## own length. Nobody saw that on plain sleeves; on a body made with Meshy it shows. This makes a reach out of every such jump
## and gives the arms a steady roll. Trunk, legs, sword hand and sword stay as recorded, and so does the time of every blow.
## Only on guard he was recorded walking on the spot: there his feet are set down, and his knees carry the sway of his trunk.
## godot --headless --path . -s tools/paper-crane-export/mend_moves.gd -- ronin 13   (figure, and the hands that may be moved: 14 holds the sword)
## It starts from the recorded file: git show 76da7e5:assets/common/ronin_moves.res > assets/common/ronin_moves.res

const FAR := .13             ## metres from one picture to the next, seen from the chest, that no arm makes on its own
const REACH := 4             ## pictures before and after a jump that become part of the reach
const HEAD := Vector3(0, .80, .03) ## seen from the chest: the middle of what a hand must go round
const BULK := .17
const PLANTED := { "e_stance": 14 } ## movement, and the picture of it whose feet he keeps
const REST: Array[Vector3] = [Vector3(.8, -.6, 0), Vector3(-.8, -.6, 0)]
const MIDDLE: Array[Vector3] = [Vector3(.5, -.2, .84), Vector3(-.5, -.2, .84)] ## where an arm mostly points


func _initialize() -> void:
	var args := OS.get_cmdline_user_args(); var who := ""; var hands := {}
	for a in args:
		if a.is_valid_int(): hands[who].append(int(a) - 13)
		else: who = a; hands[who] = []
	for w: String in hands: _mend(w, hands[w])
	quit()


func _mend(who: String, free: Array) -> void:
	var path := "res://assets/common/%s_moves.res" % who; var tex: Texture2D = load(path); var im := tex.get_image(); var kind := im.get_format(); im.convert(Image.FORMAT_RGBAF)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/common/%s.json" % who)); var reached := 0
	for n: String in info.clips:
		var c: Array = info.clips[n]; var first := int(c[0]); var many := int(c[1]); var loop := int(c[3]) if c.size() > 3 else 0
		for e: int in [0, 1]:
			var rows: Array = []
			for k in many: rows.append(_arm(im, first + k, e))
			if e in free: reached += _reach(rows, e, loop)
			for k in many: _write(im, first + k, e, rows[k])
		if n in PLANTED: for k in many: if k != PLANTED[n]: _plant(im, first + k, first + int(PLANTED[n]))
		if n in PLANTED: _plant(im, first + int(PLANTED[n]), first + int(PLANTED[n]))
	im.convert(kind); var o := ImageTexture.create_from_image(im)
	print(who, " ", error_string(ResourceSaver.save(o, path, ResourceSaver.FLAG_COMPRESS)), ", jumps made into a reach: ", reached)


static func _take(im: Image, row: int, q: int) -> Transform3D:
	var a := im.get_pixel(q * 3, row); var b := im.get_pixel(q * 3 + 1, row); var c := im.get_pixel(q * 3 + 2, row)
	return Transform3D(Basis(Vector3(a.r, b.r, c.r), Vector3(a.g, b.g, c.g), Vector3(a.b, b.b, c.b)), Vector3(a.a, b.a, c.a))


static func _set_part(im: Image, row: int, q: int, m: Transform3D) -> void:
	for k in 3: im.set_pixel(q * 3 + k, row, Color(m.basis.x[k], m.basis.y[k], m.basis.z[k], m.origin[k]))


## One arm, seen from the chest
static func _arm(im: Image, row: int, e: int) -> Dictionary:
	var chest := _take(im, row, 1); var home := chest.affine_inverse(); var hand := home * _take(im, row, 13 + e)
	return { shoulder = home * _take(im, row, 3 + e).origin, elbow = home * _take(im, row, 5 + e).origin, hand = hand.origin, turn = hand.basis.orthonormalized().get_rotation_quaternion() }


## Feet as in the row `like`; hips where the trunk has them; the legs between
static func _plant(im: Image, row: int, like: int) -> void:
	var was := _take(im, like, 0); var hips := Transform3D(was.basis, _take(im, row, 0).origin); var by := hips * was.affine_inverse()
	_set_part(im, row, 29, by * _take(im, like, 29)); _set_part(im, row, 17, _take(im, like, 17)); _set_part(im, row, 0, hips)
	for e in 2:
		var t := _take(im, like, 7 + e); var s := _take(im, like, 9 + e); var f := _take(im, like, 15 + e)
		var r := { shoulder = t.origin, elbow = s.origin, hand = f.origin }; var pole := _pole(r); var o := { shoulder = by * t.origin, hand = f.origin }
		_bend(o, pole, t.origin.distance_to(s.origin), s.origin.distance_to(f.origin))
		_set_part(im, row, 7 + e, Transform3D(Basis(Quaternion((s.origin - t.origin).normalized(), (o.elbow - o.shoulder).normalized())) * t.basis, o.shoulder))
		_set_part(im, row, 9 + e, Transform3D(Basis(Quaternion((f.origin - s.origin).normalized(), (o.hand - o.elbow).normalized())) * s.basis, o.elbow)); _set_part(im, row, 15 + e, f)


## Finds the jumps and lays a reach over each. Gives back how many
static func _reach(rows: Array, e: int, loop: int) -> int:
	var bad: Array[int] = []; var last := rows.size() - 1
	for k in range(1, rows.size()):
		if (rows[k].hand - rows[k - 1].hand).length() > FAR or (rows[k].elbow - rows[k - 1].elbow).length() > FAR: bad.append(k)
	var many := 0; var i := 0
	while i < bad.size():
		var from := bad[i]; var to := bad[i]
		while i + 1 < bad.size() and bad[i + 1] - to <= REACH: i += 1; to = bad[i]
		i += 1; many += 1
		var a := maxi(0, from - 1 - REACH); var b := mini(last, to + REACH)
		# nothing is touched where a movement goes round
		if loop and b >= loop and a <= loop: continue
		var A: Dictionary = rows[a]; var B: Dictionary = rows[b]; var span := float(b - a)
		var va: Vector3 = ((A.hand - rows[a - 1].hand) if a > 0 else Vector3.ZERO).limit_length(.05) * span; var vb: Vector3 = ((rows[b + 1].hand - B.hand) if b < last else Vector3.ZERO).limit_length(.05) * span
		# the way the elbow looks goes along with the arm; what is still missing at the end is turned in on the way
		var pole: Vector3 = _pole(A); var way: Vector3 = (A.hand - A.shoulder).normalized(); var poles: Array[Vector3] = []; var ways: Array[Vector3] = []
		for k in range(a + 1, b):
			var u := (k - a) / span; var s := smoothstep(0.0, 1.0, u); var r: Dictionary = rows[k]
			var at: Vector3 = A.hand * (2 * u * u * u - 3 * u * u + 1) + va * (u * u * u - 2 * u * u + u) + B.hand * (3 * u * u - 2 * u * u * u) + vb * (u * u * u - u * u)
			# in a bow to his own side: round his head and round his chest
			at.x += (.14 - .28 * e) * sin(PI * u)
			var off := at - Vector3(0, clampf(at.y, 0.0, HEAD.y), HEAD.z); if off.length() < BULK: at += (off + Vector3(.03 - .06 * e, 0, .03)).normalized() * (BULK - off.length())
			r.hand = at; r.turn = (A.turn as Quaternion).slerp(B.turn, s)
			var d: Vector3 = (at - r.shoulder).normalized(); pole = Quaternion(way, d) * pole; way = d; poles.append(pole); ways.append(d)
		var end: Vector3 = (B.hand - B.shoulder).normalized(); var miss := (Quaternion(way, end) * pole).signed_angle_to(_pole(B), end)
		for k in range(a + 1, b): _bend(rows[k], poles[k - a - 1].rotated(ways[k - a - 1], miss * smoothstep(0.0, 1.0, (k - a) / span)), (A.elbow - A.shoulder).length(), (A.hand - A.elbow).length())
	return many


## Which way the elbow looks
static func _pole(r: Dictionary) -> Vector3:
	var d: Vector3 = (r.hand - r.shoulder).normalized(); var p: Vector3 = r.elbow - r.shoulder; p -= d * p.dot(d); return p.normalized()


## Two bones to where the hand is
static func _bend(r: Dictionary, pole: Vector3, upper: float, lower: float) -> void:
	var d: Vector3 = r.hand - r.shoulder; var l := clampf(d.length(), absf(upper - lower) + .05, upper + lower - .002); d = d.normalized(); r.hand = r.shoulder + d * l
	var x := (l * l + upper * upper - lower * lower) / (2.0 * l); pole = (pole - d * pole.dot(d)).normalized()
	r.elbow = r.shoulder + d * x + pole * sqrt(maxf(0.0, upper * upper - x * x))


## The arm as parts again. The roll of the upper arm is the one it has when it swings from its middle; the forearm takes it over
static func _write(im: Image, row: int, e: int, r: Dictionary) -> void:
	var chest := _take(im, row, 1); var rest := REST[e]; var mid := MIDDLE[e].normalized()
	var up := Basis(Quaternion(mid, (r.elbow - r.shoulder).normalized())) * Basis(Quaternion(rest, mid))
	var low := Basis(Quaternion((up * rest).normalized(), (r.hand - r.elbow).normalized())) * up
	_set_part(im, row, 3 + e, chest * Transform3D(up, r.shoulder)); _set_part(im, row, 5 + e, chest * Transform3D(low, r.elbow)); _set_part(im, row, 11 + e, chest * Transform3D(low, r.elbow))
	_set_part(im, row, 13 + e, chest * Transform3D(Basis(r.turn), r.hand))
