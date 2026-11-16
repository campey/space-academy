extends GutTest
# Toy planet from the spec: R = 100 km, mu = 4.0e11 m^3/s^2.
const MU := 4.0e11
const R_PLANET := 100000.0
const R_LAUNCH := 120000.0

func test_circular_speed_matches_formula() -> void:
	assert_almost_eq(OrbitMath.circular_speed(MU, R_LAUNCH), sqrt(MU / R_LAUNCH), 1e-6)
	assert_almost_eq(OrbitMath.circular_speed(MU, R_LAUNCH), 1825.74, 0.01)

func test_escape_speed_is_sqrt2_times_circular() -> void:
	var vc := OrbitMath.circular_speed(MU, R_LAUNCH)
	assert_almost_eq(OrbitMath.escape_speed(MU, R_LAUNCH), vc * sqrt(2.0), 1e-6)
	assert_almost_eq(OrbitMath.escape_speed(MU, R_LAUNCH), 2581.99, 0.01)

func test_circular_orbit_has_equal_apsides() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH))
	var el := OrbitMath.elements(MU, pos, vel)
	assert_true(el.bound)
	assert_almost_eq(el.apoapsis, R_LAUNCH, 1.0)
	assert_almost_eq(el.periapsis, R_LAUNCH, 1.0)
	assert_almost_eq(el.eccentricity, 0.0, 1e-6)

func test_tangential_launch_at_periapsis_gives_ellipse() -> void:
	# Faster than circular, launched tangentially: launch point is periapsis.
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH) * 1.2)
	var el := OrbitMath.elements(MU, pos, vel)
	assert_true(el.bound)
	assert_almost_eq(el.periapsis, R_LAUNCH, 1.0)
	assert_gt(el.apoapsis, R_LAUNCH)
	# vis-viva cross-check at apoapsis: v_a = v_p * r_p / r_a (angular momentum).
	var v_a: float = vel.length() * R_LAUNCH / el.apoapsis
	var energy_a: float = 0.5 * v_a * v_a - MU / el.apoapsis
	var energy_p: float = 0.5 * vel.length_squared() - MU / R_LAUNCH
	assert_almost_eq(energy_a, energy_p, abs(energy_p) * 1e-6)

func test_tangential_launch_slower_than_circular_puts_launch_at_apoapsis() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH) * 0.9)
	var el := OrbitMath.elements(MU, pos, vel)
	assert_almost_eq(el.apoapsis, R_LAUNCH, 1.0)
	assert_lt(el.periapsis, R_LAUNCH)

func test_at_escape_speed_is_unbound() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.escape_speed(MU, R_LAUNCH) * 1.01)
	var el := OrbitMath.elements(MU, pos, vel)
	assert_false(el.bound)
	assert_eq(el.apoapsis, INF)

func test_outcome_crashed_when_periapsis_below_surface() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH) * 0.5)
	assert_eq(OrbitMath.outcome(MU, R_PLANET, pos, vel), "crashed")

func test_outcome_orbit_when_stable() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH) * 1.1)
	assert_eq(OrbitMath.outcome(MU, R_PLANET, pos, vel), "orbit")

func test_outcome_escaped_above_escape_speed() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.escape_speed(MU, R_LAUNCH) * 1.05)
	assert_eq(OrbitMath.outcome(MU, R_PLANET, pos, vel), "escaped")

func test_straight_up_launch_is_crash_not_nan() -> void:
	# Radial launch has zero angular momentum: periapsis is the planet centre.
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(1000.0, 0)
	var el := OrbitMath.elements(MU, pos, vel)
	assert_false(is_nan(el.periapsis))
	assert_eq(OrbitMath.outcome(MU, R_PLANET, pos, vel), "crashed")

func test_energy_conserved_over_orbit() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH) * 1.15)
	var e0 := OrbitMath.specific_energy(MU, pos, vel)
	var dt := 0.5
	for i in 20000:
		var s := OrbitMath.step(MU, pos, vel, dt)
		pos = s.pos
		vel = s.vel
	var e1 := OrbitMath.specific_energy(MU, pos, vel)
	assert_almost_eq(e1, e0, abs(e0) * 1e-3)

func test_trajectory_points_stop_at_ground() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH) * 0.5)
	var pts := OrbitMath.trajectory_points(MU, R_PLANET, pos, vel, 1.0, 5000)
	assert_gt(pts.size(), 2)
	assert_lt(pts.size(), 5000, "should stop when it hits the planet")
	assert_lte(pts[pts.size() - 1].length(), R_PLANET + 1.0)

func test_preview_points_close_a_bound_orbit() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH) * 1.1)
	var pts := OrbitMath.preview_points(MU, R_PLANET, pos, vel)
	assert_gt(pts.size(), 100)
	assert_lt(pts[0].distance_to(pts[pts.size() - 1]), R_LAUNCH * 0.05, "path returns near its start")

func test_preview_points_end_on_surface_for_crash() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH) * 0.5)
	var pts := OrbitMath.preview_points(MU, R_PLANET, pos, vel)
	assert_almost_eq(pts[pts.size() - 1].length(), R_PLANET, 1.0)

func test_preview_points_for_escape_keep_moving_outward() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.escape_speed(MU, R_LAUNCH) * 1.1)
	var pts := OrbitMath.preview_points(MU, R_PLANET, pos, vel)
	assert_gt(pts[pts.size() - 1].length(), R_LAUNCH * 3.0)

func test_elements_report_periapsis_direction() -> void:
	# Launched tangentially faster than circular: launch point is periapsis.
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH) * 1.2)
	var el := OrbitMath.elements(MU, pos, vel)
	assert_almost_eq(el.periapsis_dir.x, 1.0, 1e-4)
	assert_almost_eq(el.periapsis_dir.y, 0.0, 1e-4)

func test_circular_orbit_has_no_defined_periapsis_direction() -> void:
	var pos := Vector2(R_LAUNCH, 0)
	var vel := Vector2(0, OrbitMath.circular_speed(MU, R_LAUNCH))
	assert_eq(OrbitMath.elements(MU, pos, vel).periapsis_dir, Vector2.ZERO)
