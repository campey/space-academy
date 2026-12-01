extends GutTest
## Typing exact numbers instead of dragging, and the extra credit for getting a
## level right first time with them.

func _sling_level() -> Dictionary:
	return LevelTemplates.make("apoapsis", 4, false)

func test_a_typed_launch_flies_at_exactly_that_speed_and_angle() -> void:
	var g := SlingshotGame.new()
	autofree(g)
	g.setup(_sling_level(), "meerkat")
	assert_eq(g.launch_typed(1500.0, 90.0), "")
	var e: Dictionary = g.history.entries[0]
	assert_almost_eq(e.speed, 1500.0, 0.01)
	assert_almost_eq(e.angle_deg, 90.0, 0.01)

func test_a_typed_launch_faster_than_the_slingshot_is_refused() -> void:
	var g := SlingshotGame.new()
	autofree(g)
	var lv := _sling_level()
	g.setup(lv, "meerkat")
	var err := g.launch_typed(float(lv.max_speed) + 100.0, 45.0)
	assert_string_contains(err.to_lower(), "max")
	assert_eq(g.history.entries.size(), 0)

func test_only_typed_attempts_count_as_calculated() -> void:
	var g := SlingshotGame.new()
	autofree(g)
	g.setup(_sling_level(), "meerkat")
	g.launch(Vector2(0, -1500.0))
	assert_false(g.attempt_was_calculated(), "dragged")
	g._process(10.0)
	g.reset()
	g.launch_typed(1500.0, 90.0)
	assert_true(g.attempt_was_calculated(), "typed")

func test_a_typed_burn_burns_for_that_long_then_checks() -> void:
	var lv := LevelTemplates.make("burns", 2, false)
	var g := BurnGame.new()
	autofree(g)
	g.setup(lv, "meerkat")
	watch_signals(g)
	g.burn_typed(3.0, "prograde")
	for i in 20:
		g._physics_process(0.25)
	assert_signal_emitted(g, "attempt_finished")
	assert_almost_eq(g.history.entries[0].burn_time, 3.0, 0.06)
	assert_true(g.attempt_was_calculated())

func test_the_recipe_answer_typed_in_solves_the_level_first_time() -> void:
	for s in 8:
		var lv := LevelTemplates.make("gravity", s, false)
		var r := MissionMaths.recipe(lv)
		var g := SlingshotGame.new()
		autofree(g)
		g.setup(lv, "meerkat")
		watch_signals(g)
		g.launch_typed(r.needed.speed, r.needed.angle)
		g._process(10.0)
		var res: Dictionary = get_signal_parameters(g, "attempt_finished")[0]
		assert_true(GoalEvaluator.check(lv.goals, res), "seed %d" % s)

func test_launch_then_burn_is_calculated_only_if_both_were_typed() -> void:
	var lv := LevelTemplates.make("adjust", 3, false)
	var g := LaunchBurnGame.new()
	autofree(g)
	g.setup(lv, "meerkat")
	g.launch_typed(2000.0, 0.0)
	g.check_orbit()
	assert_true(g.attempt_was_calculated(), "typed launch, no burn")
	g.reset()
	g.launch(Vector2(2000.0, 0.0))
	g.check_orbit()
	assert_false(g.attempt_was_calculated(), "dragged launch")

func test_extra_credit_is_saved_per_node_keeping_the_best() -> void:
	var path := "user://test_calc.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var s := ProgressStore.new(path)
	s.load_from_disk()
	s.record_calculated("u1l1", 2)
	s.record_calculated("u1l1", 1)
	s.save()
	var s2 := ProgressStore.new(path)
	s2.load_from_disk()
	assert_eq(s2.calculated("u1l1"), 2)
	assert_eq(s2.calculated("other"), 0)
