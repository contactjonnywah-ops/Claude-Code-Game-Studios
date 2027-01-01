extends SceneTree
## Compares what he learned with how he began, on courses never used in training, each side by itself:
## godot --headless --path . -s addons/living_bodies/training/report.gd -- <posture> [wound ...]   (- for unhurt)
## One line for each: metres a second, falls for each 100 m, how much it hurts for each metre; before | after

const GIVEN := preload("res://addons/living_bodies/training/train.gd").GIVEN
const SPEED := { upright = 1.2, sitting = .32, crawling = .55 }
const MANY := 5


func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var posture := a[0]; var was := {}; var now := LivingMover.known(); var up := posture == "upright"
	for p in LivingMover.POSTURES: was[p] = { "whole": LivingMover.START[p] }; was[p].merge(GIVEN[p])  # a dizzy head is no lesson
	for wound: String in (a.slice(1) if a.size() > 1 else ["-"] + LivingMover.WOUNDS):
		var line := "| %s | %s |" % [posture, wound.replace("-", "unhurt")]
		for learned: Dictionary in [was, now]:
			var far := 0.0; var time := 0.0; var falls := 0; var pain := 0.0; var stuck := 0
			for t in MANY:
				var c := TrainingCourse.new(9000 + t, .5) if up else TrainingCourse.new(9000 + t, .3, [["flat", "rubble"], ["ramp", "flat"], ["side"], ["waves", "flat"], ["flat", "trip"]][t])
				var o := TrainingTrial.new({ course = c, posture = posture, wounds = {} if wound == "-" else { wound: 1.0 }, speed = SPEED[posture], seconds = 40.0, seed = t }, learned).run()
				far += o.far; time += o.time; falls += o.falls; pain += o.pain * o.time; stuck += int(o.stuck)
			line += " %.2f | %.1f | %.2f%s |" % [far / time, falls / maxf(far, 1.0) * 100.0, pain / maxf(far, 1.0), " stuck %d" % stuck if stuck else ""]
		print(line)
	quit()
