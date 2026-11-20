extends GutTest

const R := 100000.0

func _level(goals: Array, marker: String = "crate") -> Dictionary:
	return LevelSim.with_defaults({"id": "m", "phase": "play", "control": "slingshot", "prompt": "p",
		"goals": goals, "reference": {"prograde": 0.0, "radial": 1000.0},
		"story": {"text": "A story to tell.", "marker": marker}})

func test_a_landing_zone_marker_sits_on_the_surface_at_the_zone_angle() -> void:
	var p := MarkerArt.marker_world_pos(_level([{"type": "land_in_zone", "center_deg": 90.0, "half_width_deg": 5.0}]))
	assert_almost_eq(p.x, R, 1.0)
	assert_almost_eq(p.y, 0.0, 1.0)
	var up := MarkerArt.marker_world_pos(_level([{"type": "land_in_zone", "center_deg": 0.0, "half_width_deg": 5.0}]))
	assert_almost_eq(up.y, -R, 1.0, "zero degrees is straight above the launch point")
	var behind := MarkerArt.marker_world_pos(_level([{"type": "land_in_zone", "center_deg": -90.0, "half_width_deg": 5.0}]))
	assert_almost_eq(behind.x, -R, 1.0)

func test_a_ring_goal_marker_sits_on_the_ring() -> void:
	var p := MarkerArt.marker_world_pos(_level([{"type": "apoapsis_alt_between", "min": 40000.0, "max": 70000.0}], "station"))
	assert_almost_eq(p.length(), R + 55000.0, 1.0)
	var q := MarkerArt.marker_world_pos(_level([{"type": "apoapsis_alt_at_least", "value": 20000.0}], "balloon"))
	assert_almost_eq(q.length(), R + 20000.0, 1.0)

func test_other_goals_put_the_marker_beside_the_planet() -> void:
	var p := MarkerArt.marker_world_pos(_level([{"type": "outcome_is", "value": "orbit"}], "camera"))
	assert_gt(p.length(), R * 1.2)

func test_known_markers() -> void:
	for k in ["crate", "base", "balloon", "antenna", "flag", "camera", "station", "satellite"]:
		assert_true(MarkerArt.is_known(k), k)
	assert_false(MarkerArt.is_known("spaceship"))
