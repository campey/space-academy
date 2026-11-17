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
		"id": "t", "order": 1, "title": "T", "concept": "c",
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
	assert_eq(lib.lessons.size(), 7)

func test_unit1_lessons_are_ordered_one_to_seven() -> void:
	var lib := _all()
	var orders: Array = []
	for l in lib.lessons:
		orders.append(int(l.order))
	assert_eq(orders, [1, 2, 3, 4, 5, 6, 7])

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
	assert_eq(checked, 35)

func test_every_unit1_lesson_has_a_briefing_and_a_recap() -> void:
	for lesson in _all().lessons:
		assert_gt(lesson.intro.title.length(), 0, lesson.id)
		assert_gt(lesson.intro.body.length(), 20, lesson.id)
		assert_gte(lesson.recap.points.size(), 2, lesson.id)
		for pt in lesson.recap.points:
			assert_gt(pt.length(), 15, lesson.id)
