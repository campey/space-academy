extends GutTest

func _level(over: Dictionary = {}) -> Dictionary:
	var l := {
		"id": "t", "phase": "play", "control": "slingshot", "prompt": "x",
		"launch_radius": 120000.0, "max_speed": 3000.0, "preview": "full",
		"goals": [{"type": "any"}], "stars": {"three": 1, "two": 3},
		"reference": {"prograde": 0.0, "radial": 0.0},
	}
	l.merge(over, true)
	return LevelSim.with_defaults(l)

func test_defaults_fill_toy_planet() -> void:
	var l := _level()
	assert_eq(l.planet.radius, 100000.0)
	assert_eq(l.planet.mu, 4.0e11)

func test_start_position_is_above_planet_in_screen_space() -> void:
	var s := LevelSim.start_pos(_level())
	assert_eq(s, Vector2(0, -120000.0))

func test_slingshot_velocity_prograde_is_screen_right_radial_is_up() -> void:
	assert_eq(LevelSim.velocity_from(1000.0, 0.0), Vector2(1000.0, 0.0))
	assert_eq(LevelSim.velocity_from(0.0, 500.0), Vector2(0.0, -500.0))

func test_circular_start_evaluates_as_orbit_with_zero_eccentricity() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var r := LevelSim.evaluate_state(_level(), LevelSim.start_pos(_level()), LevelSim.velocity_from(vc, 0.0))
	assert_eq(r.outcome, "orbit")
	assert_almost_eq(r.eccentricity, 0.0, 1e-6)
	assert_almost_eq(r.apoapsis_alt, 20000.0, 1.0)

func test_crash_reports_landing_angle() -> void:
	var l := _level({"goals": [{"type": "land_in_zone", "center_deg": 10.0, "half_width_deg": 5.0}]})
	var r := LevelSim.evaluate_state(l, LevelSim.start_pos(l), LevelSim.velocity_from(600.0, 0.0))
	assert_eq(r.outcome, "crashed")
	assert_not_null(r.landing_angle_deg)
	assert_gt(r.landing_angle_deg, 0.0, "prograde throw lands ahead (clockwise on screen)")
	assert_almost_eq(r.landing_distance, deg_to_rad(r.landing_angle_deg) * 100000.0, 1.0, "arc length along the surface")

func test_stars_by_attempts() -> void:
	var l := _level({"stars": {"three": 1, "two": 3}})
	assert_eq(LevelSim.stars_for(l, 1), 3)
	assert_eq(LevelSim.stars_for(l, 2), 2)
	assert_eq(LevelSim.stars_for(l, 3), 2)
	assert_eq(LevelSim.stars_for(l, 4), 1)

func test_burn_prograde_increases_speed_by_accel_times_time() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var l := _level({"control": "burn", "burn_accel": 20.0, "start": {"prograde": vc, "radial": 0.0}})
	var end := LevelSim.simulate_burn(l, [{"dir": "prograde", "start": 0.0, "duration": 5.0}])
	var v0 := vc
	# Gravity bends the path slightly during the burn, so allow a loose tolerance.
	assert_almost_eq(end.vel.length(), v0 + 100.0, 3.0)

func test_burn_retrograde_lowers_speed() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var l := _level({"control": "burn", "burn_accel": 20.0, "start": {"prograde": vc, "radial": 0.0}})
	var end := LevelSim.simulate_burn(l, [{"dir": "retrograde", "start": 0.0, "duration": 5.0}])
	assert_lt(end.vel.length(), vc - 90.0)

func test_landing_angle_skipped_when_no_zone_goal() -> void:
	var l := _level()
	var r := LevelSim.evaluate_state(l, LevelSim.start_pos(l), LevelSim.velocity_from(600.0, 0.0))
	assert_null(r.landing_angle_deg)

func test_defaults_for_optional_level_fields() -> void:
	var l := LevelSim.with_defaults({"id": "x", "phase": "play", "control": "slingshot", "prompt": "p", "goals": [{"type": "any"}], "reference": {"prograde": 0.0, "radial": 0.0}})
	assert_eq(l.launch_radius, 120000.0)
	assert_eq(l.max_speed, 3000.0)
	assert_eq(l.preview, "full")
	assert_eq(l.stars, {"three": 1, "two": 3})

func test_start_radius_overrides_launch_radius() -> void:
	var l := _level({"control": "burn", "start": {"prograde": 1800.0, "radial": 10.0, "radius": 119000.0}})
	assert_eq(LevelSim.start_pos(l), Vector2(0, -119000.0))

func test_view_radius_fits_the_planet_and_a_bound_reference_orbit() -> void:
	var l := _level({"reference": {"prograde": 2100.0, "radial": 0.0}})
	var vr := LevelSim.view_radius(l)
	assert_gte(vr, 200000.0, "at least 2 planet radii")
	var el := OrbitMath.elements(4.0e11, LevelSim.start_pos(l), LevelSim.velocity_from(2100.0, 0.0))
	assert_gte(vr, el.apoapsis, "reference apoapsis is on screen")

func test_view_radius_for_escape_reference_is_finite() -> void:
	var l := _level({"reference": {"prograde": 2800.0, "radial": 0.0}})
	assert_lt(LevelSim.view_radius(l), 1.0e7)

func test_burn_step_matches_simulate_burn() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var l := _level({"control": "burn", "burn_accel": 20.0, "start": {"prograde": vc, "radial": 0.0}})
	var pos := LevelSim.start_pos(l)
	var vel := LevelSim.start_velocity(l)
	for i in 100:
		var s := LevelSim.burn_step(4.0e11, 20.0, pos, vel, 1, LevelSim.BURN_DT)
		pos = s.pos
		vel = s.vel
	var ref := LevelSim.simulate_burn(l, [{"dir": "prograde", "start": 0.0, "duration": 5.0}])
	assert_almost_eq(vel.length(), ref.vel.length(), 0.5)
