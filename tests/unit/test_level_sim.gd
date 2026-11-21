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

# ---- Time warp scaled to the orbit -----------------------------------------

func _burn_level(start: Dictionary, plan: Array = [], over: Dictionary = {}) -> Dictionary:
	var l := {"id": "w", "phase": "apply", "control": "burn", "prompt": "p",
		"goals": [{"type": "any"}], "burn_accel": 20.0, "start": start,
		"reference": {"plan": plan}}
	l.merge(over, true)
	return LevelSim.with_defaults(l)

func test_orbit_period_of_a_circular_start() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var l := _burn_level({"prograde": vc, "radial": 0.0})
	# T = 2 pi sqrt(r^3 / mu)
	assert_almost_eq(LevelSim.start_period(l), TAU * sqrt(pow(120000.0, 3.0) / 4.0e11), 0.5)

func test_top_warp_makes_a_circular_orbit_take_about_ten_seconds() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var steps := LevelSim.warp_steps(_burn_level({"prograde": vc, "radial": 0.0}))
	assert_eq(steps[0], 1.0, "always starts at real time")
	var top: float = steps[steps.size() - 1]
	var seconds_per_orbit: float = TAU * sqrt(pow(120000.0, 3.0) / 4.0e11) / top
	assert_gt(seconds_per_orbit, 6.0)
	assert_lt(seconds_per_orbit, 16.0)

func test_warp_steps_are_ascending_and_start_at_one() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var steps := LevelSim.warp_steps(_burn_level({"prograde": vc, "radial": 0.0}))
	assert_gte(steps.size(), 2)
	for i in range(1, steps.size()):
		assert_gt(steps[i], steps[i - 1])

func test_a_longer_orbit_gets_a_higher_top_warp() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var small := LevelSim.warp_steps(_burn_level({"prograde": vc, "radial": 0.0}))
	var high_v := OrbitMath.circular_speed(4.0e11, 250000.0)  # a lap of about 1,240 s
	var big := LevelSim.warp_steps(_burn_level({"prograde": high_v, "radial": 0.0, "radius": 250000.0}))
	assert_gt(big[big.size() - 1], small[small.size() - 1])

func test_a_level_can_set_its_own_top_warp() -> void:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var steps := LevelSim.warp_steps(_burn_level({"prograde": vc, "radial": 0.0}, [], {"warp_max": 20.0}))
	assert_eq(steps[steps.size() - 1], 20.0)


# ---- Launch then burn --------------------------------------------------------------

func _adjust_level() -> Dictionary:
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	return LevelSim.with_defaults({"id": "a", "phase": "apply", "control": "slingshot_burn", "prompt": "p",
		"goals": [{"type": "any"}], "burn_accel": 20.0, "max_speed": 3000.0,
		"reference": {"prograde": vc + 100.0, "radial": 0.0, "plan": [{"dir": "retrograde", "start": 0.0, "duration": 2.0}]}})

func test_a_reference_launch_then_burn_is_applied_in_order() -> void:
	var l := _adjust_level()
	var launch := LevelSim.velocity_from(l.reference.prograde, 0.0)
	var no_burn := LevelSim.evaluate_state(l, LevelSim.start_pos(l), launch)
	var with_burn := LevelSim.evaluate_reference(l)
	assert_lt(with_burn.apoapsis_alt, no_burn.apoapsis_alt, "the retrograde burn lowered the apoapsis")

func test_simulate_burn_from_starts_where_it_is_told() -> void:
	var l := _adjust_level()
	var pos := Vector2(0, -150000.0)
	var vel := Vector2(1500.0, 0.0)
	var end := LevelSim.simulate_burn_from(l, pos, vel, [{"dir": "prograde", "start": 0.0, "duration": 1.0}])
	assert_gt(end.vel.length(), 1500.0 + 15.0)

func test_coasting_in_big_steps_matches_fine_steps() -> void:
	var l := _adjust_level()
	var vc := OrbitMath.circular_speed(4.0e11, 120000.0)
	var pos := LevelSim.start_pos(l)
	var vel := Vector2(vc * 1.1, 0.0)
	var plan := [{"dir": "prograde", "start": 200.0, "duration": 1.0}]
	var fast := LevelSim.simulate_burn_from(l, pos, vel, plan)
	var p := pos
	var v := vel
	for i in 4020:  # 201 s at 0.05 s steps, thrusting only in [200, 201)
		var t := float(i) * 0.05
		var thrust := 1 if t >= 200.0 and t < 201.0 else 0
		var s := LevelSim.burn_step(4.0e11, 20.0, p, v, thrust, 0.05)
		p = s.pos
		v = s.vel
	assert_lt(fast.pos.distance_to(p), 200.0, "within 200 m after 200 s of coasting")
	assert_almost_eq(fast.vel.length(), v.length(), 1.0)

func test_view_radius_and_warp_cover_a_launch_then_burn_level() -> void:
	var l := _adjust_level()
	assert_gte(LevelSim.view_radius(l), 200000.0)
	var steps := LevelSim.warp_steps(l)
	assert_eq(steps[0], 1.0)
	assert_gt(steps[steps.size() - 1], 10.0)
