extends GutTest
## The maths shown to the player must be right: plugging the recipe's answer in
## exactly has to solve the level. Checked on every authored level and on
## generated levels of every skill.

func _levels() -> Array:
	var out: Array = []
	for lesson in LessonLibrary.load_all("res://lessons/unit1").lessons:
		out.append_array(lesson.levels)
	for skill in LevelTemplates.SKILLS:
		for s in 25:
			out.append(LevelTemplates.make(skill, s, false))
			out.append(LevelTemplates.make(skill, s, true))
	return out


func _launch(lv: Dictionary, needed: Dictionary) -> Vector2:
	var a := deg_to_rad(float(needed.angle))
	return LevelSim.velocity_from(needed.speed * cos(a), needed.speed * sin(a))


## Apply the recipe's numbers exactly (the player still chooses when to burn, so
## a centred burn uses the reference's timing).
func _solve(lv: Dictionary, needed: Dictionary) -> Dictionary:
	if lv.control == "slingshot":
		return LevelSim.evaluate_state(lv, LevelSim.start_pos(lv), _launch(lv, needed))
	var pos := LevelSim.start_pos(lv)
	var vel := LevelSim.start_velocity(lv) if lv.control == "burn" else _launch(lv, needed)
	if not needed.has("burn_seconds"):
		return LevelSim.evaluate_state(lv, pos, vel)
	var start := 0.0
	if needed.get("centred", false):
		var ref: Dictionary = lv.reference.plan[0]
		start = float(ref.start) + float(ref.duration) * 0.5 - float(needed.burn_seconds) * 0.5
	var end := LevelSim.simulate_burn_from(lv, pos, vel, [{"dir": needed.dir, "start": start, "duration": needed.burn_seconds}])
	return LevelSim.evaluate_state(lv, end.pos, end.vel)


func test_every_recipe_answer_solves_its_level() -> void:
	var failures: Array = []
	var checked := 0
	for lv in _levels():
		var r := MissionMaths.recipe(lv)
		if r.needed.is_empty():
			continue
		checked += 1
		if lv.control != "burn" and float(r.needed.speed) > float(lv.max_speed):
			failures.append("%s needs %d m/s but the slingshot tops out at %d" % [lv.id, roundi(r.needed.speed), roundi(lv.max_speed)])
			continue
		if not GoalEvaluator.check(lv.goals, _solve(lv, r.needed)):
			failures.append("%s: %s" % [lv.id, r.answer])
	assert_eq(failures, [], "recipes that do not solve their level")
	assert_gt(checked, 300)

func test_every_level_has_a_recipe_with_formula_lines() -> void:
	for lv in _levels():
		var r := MissionMaths.recipe(lv)
		assert_gt(r.title.length(), 3, lv.id)
		assert_gt(r.steps.size(), 0, lv.id)
		assert_gt(r.given.size(), 0, lv.id)

func test_the_mode_fades_with_the_level_phase() -> void:
	assert_eq(MissionMaths.mode_for({"phase": "play"}), "live")
	assert_eq(MissionMaths.mode_for({"phase": "apply"}), "substitute")
	assert_eq(MissionMaths.mode_for({"phase": "repack"}), "formula")

func test_substitute_mode_does_not_give_away_the_answer() -> void:
	for lv in _levels():
		var r := MissionMaths.recipe(lv)
		if r.needed.is_empty():
			continue
		var shown := "\\n".join(MissionMaths.lines(r, "substitute"))
		var key := ("%s m/s" % MissionMaths._n(r.needed.speed)) if r.needed.has("speed") else ("%.1f s" % r.needed.burn_seconds)
		assert_false(shown.contains(key), "%s leaks %s" % [lv.id, key])
		assert_string_contains(shown, "?", lv.id)

func test_formula_mode_keeps_the_givens_but_drops_the_substitution() -> void:
	var lv := LevelTemplates.make("apoapsis", 3, true)
	var r := MissionMaths.recipe(lv)
	var shown := "\\n".join(MissionMaths.lines(r, "formula"))
	assert_false(shown.contains(r.steps[0].plug), "no numbers plugged into the formula")
	assert_string_contains(shown, r.given[0], "the parameters are still shown")
	assert_string_contains(shown, "√")

func test_live_mode_shows_the_answer() -> void:
	var lv := LevelTemplates.make("gravity", 3, false)
	var r := MissionMaths.recipe(lv)
	var shown := "\\n".join(MissionMaths.lines(r, "live"))
	assert_string_contains(shown, "%s m/s" % MissionMaths._n(r.needed.speed))

func test_the_live_aim_line_predicts_where_a_throw_lands() -> void:
	for s in 15:
		var lv := LevelTemplates.make("gravity", s, false)
		var vel := LevelSim.velocity_from(lv.reference.prograde, lv.reference.radial)
		var predicted := MissionMaths.landing_angle_deg(lv, vel)
		assert_almost_eq(predicted, float(lv.goals[0].center_deg), 1.0, "seed %d" % s)
	var lv := LevelTemplates.make("apoapsis", 2, false)
	assert_string_contains(MissionMaths.live_line(lv, Vector2(0, -1500.0)), "km")


# ---- Flat ground first, then the round planet ------------------------------------

func _hop(seed_from: int, short: bool) -> Dictionary:
	for s in range(seed_from, seed_from + 200):
		var lv := LevelTemplates.make("gravity", s, false)
		if (absf(lv.goals[0].center_deg) < 9.0) == short:
			return lv
	return {}

func test_short_hops_use_the_flat_ground_parabola() -> void:
	var lv := _hop(0, true)
	assert_false(lv.is_empty(), "the generator makes short hops")
	var shown := "\\n".join(MissionMaths.lines(MissionMaths.recipe(lv), "live"))
	assert_string_contains(shown, "v = √(g × d)")
	assert_false(shown.contains("tan("), "no round-planet maths for a short hop")

func test_long_throws_compare_the_flat_guess_with_the_round_planet() -> void:
	var lv := _hop(0, false)
	var r := MissionMaths.recipe(lv)
	var shown := "\\n".join(MissionMaths.lines(r, "live"))
	assert_string_contains(shown, "tan(")
	assert_string_contains(shown.to_lower(), "flat")
	assert_true(r.has("flat_miss_km"), "says how far the flat guess would miss")

func test_the_flat_guess_really_misses_a_long_throw_and_the_round_answer_does_not() -> void:
	var lv := _hop(0, false)
	var r := MissionMaths.recipe(lv)
	assert_gt(absf(r.flat_miss_km), 3.0, "a long throw shows the flat formula failing")

func test_short_hops_get_a_close_up_view_of_the_ground() -> void:
	var lv := _hop(0, true)
	var frame := LevelSim.view_frame(lv)
	assert_lt(frame.radius, 60000.0, "zoomed in on the hop, not the whole planet")
	assert_ne(frame.center, Vector2.ZERO)
	var far := _hop(0, false)
	assert_eq(LevelSim.view_frame(far).center, Vector2.ZERO, "long throws show the whole planet")


func test_a_near_vertical_launch_predicts_the_height() -> void:
	# Lesson 2's first level: launch straight up from the surface, no target.
	var lv: Dictionary = {}
	for lesson in LessonLibrary.load_all("res://lessons/unit1").lessons:
		if lesson.id == "u1l2":
			lv = lesson.levels[0]
	assert_eq(lv.get("id"), "u1l2a")
	var line := MissionMaths.live_line(lv, LevelSim.velocity_from(0.0, 1000.0))
	assert_string_contains(line, "up to")
