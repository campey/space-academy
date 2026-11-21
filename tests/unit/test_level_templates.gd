extends GutTest
## Generated levels must always be solvable, varied, and carry a story.

const SEEDS := 60


func _check(level: Dictionary) -> bool:
	return GoalEvaluator.check(level.goals, LevelSim.evaluate_reference(level))


func test_every_skill_has_a_template() -> void:
	for skill in ["gravity", "apoapsis", "orbit", "ellipse", "escape", "burns", "circularise", "adjust"]:
		assert_true(LevelTemplates.has_template(skill), skill)
	assert_false(LevelTemplates.has_template("nonsense"))

func test_every_generated_level_is_solvable() -> void:
	for skill in LevelTemplates.SKILLS:
		for s in SEEDS:
			var lv := LevelTemplates.make(skill, s, false)
			assert_true(_check(lv), "%s seed %d: reference should pass its goals" % [skill, s])
			assert_eq(LevelSim.stars_for(lv, 1), 3)

func test_hard_levels_are_solvable_too_and_have_no_guide() -> void:
	for skill in LevelTemplates.SKILLS:
		for s in 25:
			var lv := LevelTemplates.make(skill, s, true)
			assert_true(_check(lv), "%s hard seed %d" % [skill, s])
			assert_eq(lv.preview, "off")

func test_generated_levels_pass_the_same_validation_as_authored_ones() -> void:
	for skill in LevelTemplates.SKILLS:
		for s in 20:
			var raw := LevelTemplates.make(skill, s, false)
			assert_eq(LessonLibrary.validate_level(raw), [], "%s seed %d" % [skill, s])

func test_the_same_seed_gives_the_same_level() -> void:
	for skill in LevelTemplates.SKILLS:
		assert_eq(LevelTemplates.make(skill, 7, false), LevelTemplates.make(skill, 7, false), skill)

func test_different_seeds_give_different_levels() -> void:
	for skill in LevelTemplates.SKILLS:
		var seen := {}
		for s in 20:
			var lv := LevelTemplates.make(skill, s, false)
			seen[str(lv.reference) + str(lv.goals)] = true
		assert_gte(seen.size(), 8, "%s varies its numbers" % skill)

func test_every_level_has_a_story_and_a_skill_tag() -> void:
	for skill in LevelTemplates.SKILLS:
		for s in 20:
			var lv := LevelTemplates.make(skill, s, false)
			assert_eq(lv.skill, skill)
			assert_gt(lv.story.text.length(), 25, "%s seed %d" % [skill, s])
			assert_true(lv.story.get("marker", "") == "" or MarkerArt.is_known(lv.story.marker))

func test_zone_and_ring_goals_always_have_something_to_aim_at() -> void:
	for skill in LevelTemplates.SKILLS:
		for s in 20:
			var lv := LevelTemplates.make(skill, s, false)
			for g in lv.goals:
				if g.type in ["land_in_zone", "apoapsis_alt_between", "apoapsis_alt_at_least", "periapsis_alt_between"]:
					assert_ne(lv.story.get("marker", ""), "", "%s seed %d" % [skill, s])

func test_gravity_levels_launch_from_the_surface_and_aim_at_a_landing_zone() -> void:
	var lv := LevelTemplates.make("gravity", 3, false)
	assert_eq(lv.control, "slingshot")
	assert_eq(lv.launch_radius, 100200.0)
	assert_eq(lv.goals[0].type, "land_in_zone")

func test_burn_levels_start_circular_with_a_single_planned_burn() -> void:
	var lv := LevelTemplates.make("burns", 4, false)
	assert_eq(lv.control, "burn")
	assert_almost_eq(lv.start.prograde, OrbitMath.circular_speed(4.0e11, 120000.0), 0.5)
	assert_eq(lv.reference.plan.size(), 1)

func test_escape_references_stay_within_the_power_limit() -> void:
	for s in 30:
		var lv := LevelTemplates.make("escape", s, false)
		assert_lte(Vector2(lv.reference.prograde, lv.reference.radial).length(), lv.max_speed)

func test_ids_are_unique_per_skill_and_seed() -> void:
	assert_ne(LevelTemplates.make("orbit", 1, false).id, LevelTemplates.make("orbit", 2, false).id)
	assert_ne(LevelTemplates.make("orbit", 1, false).id, LevelTemplates.make("ellipse", 1, false).id)


# ---- Circularise and adjust-after-launch ------------------------------------------

func test_circularise_levels_start_near_an_apsis_with_one_planned_burn() -> void:
	for s in 25:
		var lv := LevelTemplates.make("circularise", s, false)
		assert_eq(lv.control, "burn")
		assert_eq(lv.reference.plan.size(), 1)
		assert_gt(lv.start.radius, 100000.0)
		var el := OrbitMath.elements(4.0e11, LevelSim.start_pos(lv), LevelSim.start_velocity(lv))
		assert_true(el.bound, "starts in a real orbit")
		assert_gte(el.periapsis, 105000.0, "and not one that scrapes the ground")

func test_circularise_needs_the_burn_at_the_right_place() -> void:
	# Burning at the very start (far from the apsis) must not pass.
	var failures := 0
	for s in 20:
		var lv := LevelTemplates.make("circularise", s, false)
		var plan: Dictionary = lv.reference.plan[0].duplicate()
		plan.start = 0.0
		var end := LevelSim.simulate_burn(lv, [plan])
		if not GoalEvaluator.check(lv.goals, LevelSim.evaluate_state(lv, end.pos, end.vel)):
			failures += 1
	assert_gte(failures, 15, "timing matters: an early burn usually misses")

func test_adjust_levels_use_the_two_phase_control() -> void:
	for s in 20:
		var lv := LevelTemplates.make("adjust", s, false)
		assert_eq(lv.control, "slingshot_burn")
		assert_true(lv.reference.has("plan") and lv.reference.has("prograde"))
		assert_lte(Vector2(lv.reference.prograde, lv.reference.radial).length(), lv.max_speed)

func test_launching_alone_never_passes_an_adjust_level() -> void:
	for hard in [false, true]:
		for s in 40:
			var lv := LevelTemplates.make("adjust", s, hard)
			var launch := LevelSim.velocity_from(lv.reference.prograde, lv.reference.radial)
			var res := LevelSim.evaluate_state(lv, LevelSim.start_pos(lv), launch)
			assert_false(GoalEvaluator.check(lv.goals, res), "seed %d: the burn must be needed" % s)

func test_adjust_comes_in_both_flavours() -> void:
	var kinds := {}
	for s in 40:
		var lv := LevelTemplates.make("adjust", s, false)
		var has_ecc := false
		for g in lv.goals:
			if g.type == "eccentricity_below":
				has_ecc = true
		kinds["transfer" if has_ecc else "nudge"] = true
	assert_eq(kinds.size(), 2, "a trim burn and a transfer-and-circularise")
