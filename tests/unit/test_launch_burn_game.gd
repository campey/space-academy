extends GutTest

func _level(seed_value: int = 3, variant_hint: int = 0) -> Dictionary:
	return LevelTemplates.make("adjust", seed_value, false)

func _game(lv: Dictionary) -> LaunchBurnGame:
	var g := LaunchBurnGame.new()
	autofree(g)
	g.setup(lv, "meerkat")
	return g

func test_it_starts_by_aiming_the_launch() -> void:
	var g := _game(_level())
	assert_true(g.is_aiming())
	g.begin_thrust(1)
	assert_eq(g._thrust, 0, "no burning before the launch")

func test_launching_moves_on_to_the_burn_phase_without_grading() -> void:
	var g := _game(_level())
	watch_signals(g)
	g.launch(Vector2(2000.0, 0.0))
	assert_false(g.is_aiming())
	assert_signal_not_emitted(g, "attempt_finished", "the attempt is graded after the burn")
	assert_eq(g.meerkat_position(), LevelSim.start_pos(g.level))

func test_releasing_a_burn_after_a_launch_grades_the_attempt() -> void:
	var g := _game(_level())
	watch_signals(g)
	g.launch(Vector2(2000.0, 0.0))
	g.begin_thrust(1)
	g._physics_process(1.0)
	g.end_thrust()
	assert_signal_emitted(g, "attempt_finished")
	assert_eq(g.history.entries.size(), 1)
	var label: String = g.history.entries[0].label
	assert_string_contains(label, "Prograde")
	assert_string_contains(label, "km/h", "the launch speed is in the log line")

func test_checking_without_a_burn_is_logged_as_launch_only() -> void:
	var g := _game(_level())
	g.launch(Vector2(2000.0, 0.0))
	g.check_orbit()
	assert_string_contains(g.history.entries[0].label, "No burn")

func test_the_player_can_re_aim_before_burning() -> void:
	var g := _game(_level())
	g.launch(Vector2(2000.0, 0.0))
	g.reaim()
	assert_true(g.is_aiming())
	assert_eq(g.history.entries.size(), 0, "re-aiming is not an attempt")

func test_reset_after_an_attempt_returns_to_aiming_and_keeps_history() -> void:
	var g := _game(_level())
	g.launch(Vector2(2000.0, 0.0))
	g.check_orbit()
	g.reset()
	assert_true(g.is_aiming())
	assert_eq(g.history.entries.size(), 1)
	g.setup(_level(), "meerkat")
	assert_eq(g.history.entries.size(), 0)

func test_the_pull_maps_to_a_launch_velocity_like_the_slingshot() -> void:
	var g := _game(_level())
	var v := g.pull_to_velocity(Vector2(-SlingshotGame.MAX_PULL_PX, 0.0))
	assert_almost_eq(v.x, float(g.level.max_speed), 0.01)

func test_the_stored_reference_solves_every_kind_of_adjust_level() -> void:
	for s in 12:
		var lv := _level(s)
		var g := _game(lv)
		watch_signals(g)
		g.apply_reference()
		assert_signal_emitted(g, "attempt_finished", "seed %d" % s)
		var r: Dictionary = get_signal_parameters(g, "attempt_finished")[0]
		assert_true(GoalEvaluator.check(lv.goals, r), "seed %d" % s)
