extends GutTest
## Validation rules, plus checks that run against the real Unit 1 data.

func _good_level(over: Dictionary = {}) -> Dictionary:
	var l := {
		"id": "a", "phase": "play", "control": "slingshot", "prompt": "p",
		"goals": [{"type": "any"}], "reference": {"prograde": 100.0, "radial": 0.0},
	}
	l.merge(over, true)
	return l

func _good_lesson(levels: Array = []) -> Dictionary:
	if levels.is_empty():
		levels = [_good_level()]
	return {
		"id": "t", "order": 1, "title": "T", "concept": "c", "skill": "gravity",
		"card": {"term": "x", "title": "X", "body": "b", "visual": "v"},
		"intro": {"title": "Mission", "body": "Go."},
		"recap": {"title": "Learned", "points": ["a", "b"]},
		"levels": levels,
	}

func test_valid_lesson_has_no_errors() -> void:
	assert_eq(LessonLibrary.validate(_good_lesson()), [])

func test_unknown_goal_type_is_an_error() -> void:
	var errs := LessonLibrary.validate(_good_lesson([_good_level({"goals": [{"type": "nonsense"}]})]))
	assert_gt(errs.size(), 0)

func test_missing_goal_field_is_an_error() -> void:
	var errs := LessonLibrary.validate(_good_lesson([_good_level({"goals": [{"type": "apoapsis_alt_at_least"}]})]))
	assert_gt(errs.size(), 0)

func test_reference_over_max_speed_is_an_error() -> void:
	var errs := LessonLibrary.validate(_good_lesson([_good_level({"max_speed": 50.0})]))
	assert_gt(errs.size(), 0)

func test_phases_must_run_play_then_apply_then_repack() -> void:
	var levels := [_good_level({"id": "a", "phase": "apply"}), _good_level({"id": "b", "phase": "play"})]
	assert_gt(LessonLibrary.validate(_good_lesson(levels)).size(), 0)

func test_duplicate_level_ids_are_an_error() -> void:
	var levels := [_good_level({"id": "a"}), _good_level({"id": "a"})]
	assert_gt(LessonLibrary.validate(_good_lesson(levels)).size(), 0)

func test_burn_level_needs_start_accel_and_plan() -> void:
	var bad := _good_level({"control": "burn", "reference": {"prograde": 1.0, "radial": 0.0}})
	assert_gt(LessonLibrary.validate(_good_lesson([bad])).size(), 0)

func test_missing_intro_is_an_error() -> void:
	var l := _good_lesson()
	l.erase("intro")
	assert_gt(LessonLibrary.validate(l).size(), 0)

func test_missing_recap_is_an_error() -> void:
	var l := _good_lesson()
	l.erase("recap")
	assert_gt(LessonLibrary.validate(l).size(), 0)

func test_recap_needs_at_least_one_point() -> void:
	var l := _good_lesson()
	l.recap.points = []
	assert_gt(LessonLibrary.validate(l).size(), 0)

func test_recap_points_must_be_text() -> void:
	var l := _good_lesson()
	l.recap.points = [1, 2]
	assert_gt(LessonLibrary.validate(l).size(), 0)

func test_missing_card_is_an_error() -> void:
	var l := _good_lesson()
	l.erase("card")
	assert_gt(LessonLibrary.validate(l).size(), 0)

# ---- Real data -------------------------------------------------------------

func _all() -> Dictionary:
	return LessonLibrary.load_all("res://lessons/unit1")

func test_unit1_loads_without_errors() -> void:
	var lib := _all()
	assert_eq(lib.errors, [], "lesson files should validate")
	assert_eq(lib.lessons.size(), 8)

func test_unit1_lessons_are_ordered_one_to_seven() -> void:
	var lib := _all()
	var orders: Array = []
	for l in lib.lessons:
		orders.append(int(l.order))
	assert_eq(orders, [1, 2, 3, 4, 5, 6, 7, 8])

func test_every_lesson_follows_the_wave() -> void:
	for lesson in _all().lessons:
		var phases: Array = []
		for lv in lesson.levels:
			phases.append(lv.phase)
		assert_eq(phases, ["play", "play", "apply", "apply", "repack"], lesson.id)

func test_every_reference_solution_earns_three_stars() -> void:
	var checked := 0
	for lesson in _all().lessons:
		for lv in lesson.levels:
			var result := LevelSim.evaluate_reference(lv)
			assert_true(GoalEvaluator.check(lv.goals, result), "%s reference should pass its goals: %s" % [lv.id, result])
			assert_eq(LevelSim.stars_for(lv, 1), 3, lv.id)
			checked += 1
	assert_eq(checked, 40)

func test_every_unit1_lesson_has_a_briefing_and_a_recap() -> void:
	for lesson in _all().lessons:
		assert_gt(lesson.intro.title.length(), 0, lesson.id)
		assert_gt(lesson.intro.body.length(), 20, lesson.id)
		assert_gte(lesson.recap.points.size(), 2, lesson.id)
		for pt in lesson.recap.points:
			assert_gt(pt.length(), 15, lesson.id)

# ---- Story and skills ---------------------------------------------------------

func test_a_level_story_is_optional_but_must_be_well_formed() -> void:
	var ok := _good_level({"story": {"text": "Fetch the crate.", "marker": "crate"}})
	assert_eq(LessonLibrary.validate(_good_lesson([ok])), [])
	var no_marker := _good_level({"story": {"text": "Just a story."}})
	assert_eq(LessonLibrary.validate(_good_lesson([no_marker])), [])
	var bad_marker := _good_level({"story": {"text": "x story here", "marker": "spaceship"}})
	assert_gt(LessonLibrary.validate(_good_lesson([bad_marker])).size(), 0)
	var no_text := _good_level({"story": {"marker": "crate"}})
	assert_gt(LessonLibrary.validate(_good_lesson([no_text])).size(), 0)

func test_a_lesson_needs_a_skill() -> void:
	var l := _good_lesson()
	l.erase("skill")
	assert_gt(LessonLibrary.validate(l).size(), 0)

func test_every_unit1_level_has_a_story_with_a_known_marker() -> void:
	var skills := {}
	for lesson in _all().lessons:
		skills[lesson.skill] = true
		for lv in lesson.levels:
			assert_true(lv.has("story"), "%s has a story" % lv.id)
			assert_gt(lv.story.text.length(), 25, lv.id)
			assert_true(lv.story.get("marker", "") == "" or MarkerArt.is_known(lv.story.marker), lv.id)
	assert_eq(skills.size(), 8, "one skill per lesson")

func test_levels_with_a_zone_or_ring_goal_show_a_marker() -> void:
	for lesson in _all().lessons:
		for lv in lesson.levels:
			for g in lv.goals:
				if g.type in ["land_in_zone", "apoapsis_alt_between", "apoapsis_alt_at_least"]:
					assert_ne(lv.story.get("marker", ""), "", "%s has something to aim at" % lv.id)


func test_launch_then_burn_levels_need_a_launch_a_plan_and_an_engine() -> void:
	var ok := _good_level({"control": "slingshot_burn", "burn_accel": 20.0,
		"reference": {"prograde": 100.0, "radial": 0.0, "plan": [{"dir": "prograde", "start": 0.0, "duration": 1.0}]}})
	assert_eq(LessonLibrary.validate(_good_lesson([ok])), [])
	var no_plan := _good_level({"control": "slingshot_burn", "burn_accel": 20.0, "reference": {"prograde": 100.0, "radial": 0.0}})
	assert_gt(LessonLibrary.validate(_good_lesson([no_plan])).size(), 0)
	var no_engine := _good_level({"control": "slingshot_burn", "reference": {"prograde": 100.0, "radial": 0.0, "plan": [{"dir": "prograde", "start": 0.0, "duration": 1.0}]}})
	assert_gt(LessonLibrary.validate(_good_lesson([no_engine])).size(), 0)
