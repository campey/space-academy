extends GutTest

func _res(over: Dictionary = {}) -> Dictionary:
	var r := {"outcome": "crashed", "apoapsis_alt": 41000.0, "periapsis_alt": -80000.0,
		"eccentricity": 0.9, "landing_angle_deg": null, "landing_distance": null}
	r.merge(over, true)
	return r

func test_angle_is_measured_up_from_the_forward_horizon() -> void:
	assert_almost_eq(LevelSim.launch_angle_deg(Vector2(1000, 0)), 0.0, 0.01)
	assert_almost_eq(LevelSim.launch_angle_deg(Vector2(0, -1000)), 90.0, 0.01)
	assert_almost_eq(LevelSim.launch_angle_deg(Vector2(1000, -1000)), 45.0, 0.01)
	assert_almost_eq(LevelSim.launch_angle_deg(Vector2(-1000, 0)), 180.0, 0.01)
	assert_almost_eq(LevelSim.launch_angle_deg(Vector2(1000, 1000)), -45.0, 0.01)

func test_describe_orbit() -> void:
	var s := AttemptLog.describe(_res({"outcome": "orbit", "apoapsis_alt": 80000.0, "periapsis_alt": 20000.0}))
	assert_eq(s, "Orbit, high 80 km, low 20 km")

func test_describe_escape() -> void:
	assert_eq(AttemptLog.describe(_res({"outcome": "escaped", "apoapsis_alt": INF})), "Escaped")

func test_describe_fell_back_reports_the_peak() -> void:
	assert_eq(AttemptLog.describe(_res()), "Fell back, peak 41 km")

func test_describe_landing_ahead_and_behind() -> void:
	assert_eq(AttemptLog.describe(_res({"landing_distance": 45000.0})), "Landed 45 km ahead")
	assert_eq(AttemptLog.describe(_res({"landing_distance": -21000.0})), "Landed 21 km behind")

func test_new_entry_is_pending_with_no_outcome() -> void:
	var log := AttemptLog.new()
	var e := log.add("30°  500 m/s")
	assert_false(e.resolved)
	assert_eq(e.summary, "")
	assert_false(e.passed)

func test_entry_keeps_its_label_and_extra_data() -> void:
	var log := AttemptLog.new()
	var e := log.add("Prograde 2 s", PackedVector2Array(), {"dv": 40.0})
	assert_eq(e.label, "Prograde 2 s")
	assert_eq(e.dv, 40.0)

func test_resolve_fills_in_the_latest_pending_entry() -> void:
	var log := AttemptLog.new()
	log.add("30°  500 m/s")
	log.resolve_last("Fell back, peak 4 km", true)
	assert_true(log.entries[0].resolved)
	assert_eq(log.entries[0].summary, "Fell back, peak 4 km")
	assert_true(log.entries[0].passed)

func test_log_numbers_attempts_and_returns_newest_first() -> void:
	var log := AttemptLog.new()
	for i in 3:
		log.add("launch %d" % i)
		log.resolve_last("x", false)
	var recent := log.recent(2)
	assert_eq(recent.size(), 2)
	assert_eq(recent[0].number, 3)
	assert_eq(recent[1].number, 2)

func test_clear_empties_the_log() -> void:
	var log := AttemptLog.new()
	log.add("a")
	log.clear()
	assert_eq(log.entries.size(), 0)
	assert_eq(log.add("b").number, 1, "numbering restarts")

# ---- Slingshot integration -------------------------------------------------

func _level() -> Dictionary:
	return LevelSim.with_defaults({"id": "x", "phase": "play", "control": "slingshot", "prompt": "p",
		"goals": [{"type": "apoapsis_alt_at_least", "value": 40000.0}],
		"reference": {"prograde": 0.0, "radial": 1200.0}})

func test_a_launch_in_flight_does_not_reveal_its_outcome() -> void:
	var g := SlingshotGame.new()
	g.setup(_level(), "meerkat")
	g.launch(Vector2(500, -300))
	assert_eq(g.history.entries.size(), 1, "the launch is logged straight away")
	var e: Dictionary = g.history.entries[0]
	assert_almost_eq(e.angle_deg, 30.96, 0.05, "angle is an input, so it is shown")
	assert_almost_eq(e.speed, 583.1, 0.2)
	assert_false(e.resolved, "outcome is hidden while in flight")
	assert_eq(e.summary, "")
	g._process(1.0)  # part-way through the flight
	assert_false(g.history.entries[0].resolved)
	assert_eq(g.visible_trails().size(), 0, "no ghost trail of the flight in progress")
	g.free()

func test_the_outcome_appears_when_the_flight_completes() -> void:
	var g := SlingshotGame.new()
	g.setup(_level(), "meerkat")
	g.launch(Vector2(500, -300))
	g._process(10.0)
	var e: Dictionary = g.history.entries[0]
	assert_true(e.resolved)
	assert_false(e.passed, "too weak for a 40 km peak")
	assert_string_contains(e.summary, "Fell back")
	assert_eq(g.visible_trails().size(), 1, "the finished flight leaves a ghost trail")
	g.free()

func test_history_survives_a_retry_but_not_a_new_level() -> void:
	var g := SlingshotGame.new()
	g.setup(_level(), "meerkat")
	g.launch(Vector2(500, -300))
	g._process(10.0)
	g.reset()
	g.launch(Vector2(0, -1200))
	g._process(10.0)
	assert_eq(g.history.entries.size(), 2, "retries keep the mission history")
	assert_true(g.history.entries[1].passed)
	g.setup(_level(), "meerkat")
	assert_eq(g.history.entries.size(), 0, "a new level starts a new mission")
	g.free()

func test_reset_mid_flight_does_not_leave_an_entry_stuck_pending() -> void:
	var g := SlingshotGame.new()
	g.setup(_level(), "meerkat")
	g.launch(Vector2(500, -300))
	g.reset()
	assert_true(g.history.entries[0].resolved)
	g.free()

# ---- Orbits keep going once the objective is met ---------------------------

func _orbit_level() -> Dictionary:
	return LevelSim.with_defaults({"id": "o", "phase": "apply", "control": "slingshot", "prompt": "p",
		"goals": [{"type": "outcome_is", "value": "orbit"}],
		"reference": {"prograde": 2000.0, "radial": 0.0}})

func test_a_passed_orbit_keeps_orbiting_after_the_flight_animation() -> void:
	var g := SlingshotGame.new()
	g.setup(_orbit_level(), "meerkat")
	g.apply_reference()
	g._process(10.0)  # flight animation completes
	assert_true(g.is_orbiting(), "objective met and the path is a closed orbit")
	var a: Vector2 = g.meerkat_position()
	g._process(0.8)
	var b: Vector2 = g.meerkat_position()
	g._process(0.8)
	var c: Vector2 = g.meerkat_position()
	assert_gt(a.distance_to(b), 1000.0, "keeps moving")
	assert_gt(b.distance_to(c), 1000.0, "keeps moving")
	for i in 40:
		g._process(0.5)
		var r := g.meerkat_position().length()
		assert_gt(r, 100000.0, "stays above the surface")
		assert_lt(r, 200000.0, "stays on its orbit")
	g.free()

func test_a_crash_or_failed_orbit_does_not_keep_moving() -> void:
	var g := SlingshotGame.new()
	g.setup(_orbit_level(), "meerkat")
	g.launch(Vector2(300, -100))  # falls back: goal not met
	g._process(10.0)
	assert_false(g.is_orbiting())
	var a: Vector2 = g.meerkat_position()
	g._process(1.0)
	assert_eq(g.meerkat_position(), a)
	g.free()

func test_reset_stops_the_orbit() -> void:
	var g := SlingshotGame.new()
	g.setup(_orbit_level(), "meerkat")
	g.apply_reference()
	g._process(10.0)
	g.reset()
	assert_false(g.is_orbiting())
	g.free()

func test_burn_game_keeps_coasting_after_a_passed_orbit() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var level := LevelSim.with_defaults({"id": "b", "phase": "apply", "control": "burn", "prompt": "p",
		"goals": [{"type": "outcome_is", "value": "orbit"}], "burn_accel": 20.0,
		"start": {"prograde": vc, "radial": 0.0}, "reference": {"plan": []}})
	var g := BurnGame.new()
	g.setup(level, "meerkat")
	g.check_orbit()
	assert_true(g.is_orbiting())
	var a: Vector2 = g.meerkat_position()
	g._physics_process(1.0)
	assert_gt(g.meerkat_position().distance_to(a), 1000.0, "coasts along the orbit")
	g.reset()
	assert_false(g.is_orbiting())
	g.free()

# ---- Burn game: releasing the button checks the orbit -----------------------

func _burn_level() -> Dictionary:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	return LevelSim.with_defaults({"id": "b", "phase": "play", "control": "burn", "prompt": "p",
		"goals": [{"type": "any"}], "burn_accel": 20.0,
		"start": {"prograde": vc, "radial": 0.0}, "reference": {"plan": []}})

func test_releasing_prograde_after_a_burn_checks_the_orbit() -> void:
	var g := BurnGame.new()
	g.setup(_burn_level(), "meerkat")
	watch_signals(g)
	g.begin_thrust(1)
	g._physics_process(1.0)
	assert_signal_not_emitted(g, "attempt_finished", "still burning")
	g.end_thrust()
	assert_signal_emitted(g, "attempt_finished")
	var r: Dictionary = get_signal_parameters(g, "attempt_finished")[0]
	assert_gt(r.apoapsis_alt, 20000.0, "the burn raised the apoapsis")
	g.free()

func test_releasing_retrograde_also_checks() -> void:
	var g := BurnGame.new()
	g.setup(_burn_level(), "meerkat")
	watch_signals(g)
	g.begin_thrust(-1)
	g._physics_process(1.0)
	g.end_thrust()
	assert_signal_emitted(g, "attempt_finished")
	g.free()

func test_a_tap_that_never_applied_thrust_does_not_check() -> void:
	var g := BurnGame.new()
	g.setup(_burn_level(), "meerkat")
	watch_signals(g)
	g.begin_thrust(1)
	g.end_thrust()
	assert_signal_not_emitted(g, "attempt_finished")
	g.free()

func test_after_a_check_more_thrust_is_ignored_until_reset() -> void:
	var g := BurnGame.new()
	g.setup(_burn_level(), "meerkat")
	g.begin_thrust(1)
	g._physics_process(0.5)
	g.end_thrust()
	var v0: float = g._vel.length()
	g.begin_thrust(1)
	assert_eq(g._thrust, 0, "locked after the check")
	g.reset()
	g.begin_thrust(1)
	assert_eq(g._thrust, 1, "reset re-arms the burn buttons")
	g.free()


# ---- Burn game log ----------------------------------------------------------

func test_a_prograde_burn_is_logged_with_direction_and_delta_v() -> void:
	var g := BurnGame.new()
	g.setup(_burn_level(), "meerkat")
	g.begin_thrust(1)
	g._physics_process(2.0)
	g.end_thrust()
	assert_eq(g.history.entries.size(), 1)
	var e: Dictionary = g.history.entries[0]
	assert_string_contains(e.label, "Prograde")
	assert_string_contains(e.label, "+")
	assert_almost_eq(e.dv, 40.0, 3.0, "20 m/s^2 for about 2 s")
	assert_true(e.resolved, "a burn is graded the moment you let go")
	assert_ne(e.summary, "")
	g.free()

func test_a_retrograde_burn_is_logged_with_a_negative_delta_v() -> void:
	var g := BurnGame.new()
	g.setup(_burn_level(), "meerkat")
	g.begin_thrust(-1)
	g._physics_process(2.0)
	g.end_thrust()
	var e: Dictionary = g.history.entries[0]
	assert_string_contains(e.label, "Retrograde")
	assert_lt(e.dv, 0.0)
	g.free()

func test_burn_history_survives_a_retry_but_not_a_new_level() -> void:
	var g := BurnGame.new()
	g.setup(_burn_level(), "meerkat")
	g.begin_thrust(1)
	g._physics_process(1.0)
	g.end_thrust()
	g.reset()
	g.begin_thrust(-1)
	g._physics_process(1.0)
	g.end_thrust()
	assert_eq(g.history.entries.size(), 2)
	g.setup(_burn_level(), "meerkat")
	assert_eq(g.history.entries.size(), 0)
	g.free()

func test_checking_without_burning_is_logged_as_such() -> void:
	var g := BurnGame.new()
	g.setup(_burn_level(), "meerkat")
	g.check_orbit()
	assert_string_contains(g.history.entries[0].label, "No burn")
	g.free()

func test_burn_trails_show_the_orbit_each_attempt_left_you_in() -> void:
	var g := BurnGame.new()
	g.setup(_burn_level(), "meerkat")
	g.begin_thrust(1)
	g._physics_process(1.0)
	g.end_thrust()
	assert_eq(g.visible_trails().size(), 1)
	assert_gt(g.history.entries[0].path.size(), 10)
	g.free()
