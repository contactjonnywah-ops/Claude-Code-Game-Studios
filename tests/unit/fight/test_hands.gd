extends RefCounted
## In no recording does a forearm turn further than one can: tools/paper-crane-export/mend_hands.py sees to it

const FIGURES := ["hero", "ronin", "duelist", "spear", "shield", "brute", "bow", "chain"]
const UP := 87.0          ## degrees, palm up; the tool stops at 85
const DOWN := 77.0        ## degrees, palm down; the tool stops at 75
const BENT := 30.0        ## degrees; an elbow nearer than that to straight or to shut has no side it folds to, and the drawn forearm counts
const EVERY := 3          ## only every so many pictures, to be quick


func test_no_recorded_palm_turns_too_far() -> String:
	for who: String in FIGURES:
		var im := (load("res://assets/common/%s_moves.res" % who) as Texture2D).get_image(); im.convert(Image.FORMAT_RGBAF)
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/common/%s.json" % who))
		for n: String in info.clips:
			var c: Array = info.clips[n]; var straight: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			for r in range(0, int(c[1]), EVERY):
				var parts: Array[Transform3D] = []; for q in 18: parts.append(_part(im, int(c[0]) + r, q))
				var p := LivingBody.outline(parts, parts[LivingBody.Part.HAND_R].origin); var limbs := LivingBody.limbs(p, straight.duplicate())
				for e in 2:
					var out := 1.0 - 2.0 * e; var bent := rad_to_deg((p[LivingBody.ELB_L + e] - p[LivingBody.SHO_L + e]).angle_to(p[LivingBody.HAN_L + e] - p[LivingBody.ELB_L + e]))
					var fore: Basis = limbs[5 + e] if bent > BENT and bent < 180.0 - BENT else parts[5 + e].basis.orthonormalized(); var turn := rad_to_deg(_about((fore.inverse() * parts[13 + e].basis.orthonormalized()).get_rotation_quaternion(), (LivingBody.ARM * Vector3(out, 1, 1)).normalized())) * out
					if turn < -UP or turn > DOWN: return "%s %s, picture %d: the %s palm is turned %.0f degrees" % [who, n, r, ["left", "right"][e], turn]
	return ""


func _part(im: Image, row: int, q: int) -> Transform3D:
	var a := im.get_pixel(q * 3, row); var b := im.get_pixel(q * 3 + 1, row); var c := im.get_pixel(q * 3 + 2, row)
	return Transform3D(Basis(Vector3(a.r, b.r, c.r), Vector3(a.g, b.g, c.g), Vector3(a.b, b.b, c.b)), Vector3(a.a, b.a, c.a))


## How far a turn goes round this line
func _about(q: Quaternion, line: Vector3) -> float: return wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(line), q.w), -PI, PI)
