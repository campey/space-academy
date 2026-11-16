extends GutTest

func _result(over: Dictionary = {}) -> Dictionary:
	var r := {
		"outcome": "orbit", "apoapsis_alt": 50000.0, "periapsis_alt": 10000.0,
		"eccentricity": 0.05, "landing_angle_deg": null,
	}
	r.merge(over, true)
	return r

func test_any_always_passes() -> void:
	assert_true(GoalEvaluator.check([{"type": "any"}], _result({"outcome": "crashed"})))

func test_empty_goal_list_passes() -> void:
	assert_true(GoalEvaluator.check([], _result()))

func test_apoapsis_alt_at_least() -> void:
	var g := [{"type": "apoapsis_alt_at_least", "value": 40000.0}]
	assert_true(GoalEvaluator.check(g, _result()))
	assert_false(GoalEvaluator.check(g, _result({"apoapsis_alt": 39999.0})))

func test_apoapsis_alt_between_rejects_unbound() -> void:
	var g := [{"type": "apoapsis_alt_between", "min": 40000.0, "max": 60000.0}]
	assert_true(GoalEvaluator.check(g, _result()))
	assert_false(GoalEvaluator.check(g, _result({"apoapsis_alt": INF})))

func test_periapsis_alt_at_least() -> void:
	var g := [{"type": "periapsis_alt_at_least", "value": 5000.0}]
	assert_true(GoalEvaluator.check(g, _result()))
	assert_false(GoalEvaluator.check(g, _result({"periapsis_alt": 4000.0})))

func test_periapsis_alt_between() -> void:
	var g := [{"type": "periapsis_alt_between", "min": 5000.0, "max": 12000.0}]
	assert_true(GoalEvaluator.check(g, _result()))
	assert_false(GoalEvaluator.check(g, _result({"periapsis_alt": 13000.0})))

func test_outcome_is() -> void:
	var g := [{"type": "outcome_is", "value": "escaped"}]
	assert_false(GoalEvaluator.check(g, _result()))
	assert_true(GoalEvaluator.check(g, _result({"outcome": "escaped"})))

func test_eccentricity_below_requires_orbit() -> void:
	var g := [{"type": "eccentricity_below", "value": 0.1}]
	assert_true(GoalEvaluator.check(g, _result()))
	assert_false(GoalEvaluator.check(g, _result({"eccentricity": 0.2})))
	assert_false(GoalEvaluator.check(g, _result({"outcome": "crashed", "eccentricity": 0.0})))

func test_land_in_zone() -> void:
	var g := [{"type": "land_in_zone", "center_deg": 20.0, "half_width_deg": 4.0}]
	assert_true(GoalEvaluator.check(g, _result({"outcome": "crashed", "landing_angle_deg": 23.0})))
	assert_false(GoalEvaluator.check(g, _result({"outcome": "crashed", "landing_angle_deg": 25.0})))
	assert_false(GoalEvaluator.check(g, _result()), "no landing angle means no landing")

func test_all_goals_must_pass() -> void:
	var g := [
		{"type": "outcome_is", "value": "orbit"},
		{"type": "apoapsis_alt_at_least", "value": 90000.0},
	]
	assert_false(GoalEvaluator.check(g, _result()))

func test_unknown_goal_type_fails_loudly() -> void:
	assert_false(GoalEvaluator.is_known_type("nonsense"))
	assert_true(GoalEvaluator.is_known_type("land_in_zone"))

func test_describe_failure_for_low_apoapsis() -> void:
	var g := [{"type": "apoapsis_alt_at_least", "value": 40000.0}]
	var msg := GoalEvaluator.describe_failure(g, _result({"apoapsis_alt": 25000.0}))
	assert_string_contains(msg, "25")
	assert_string_contains(msg, "40")

func test_describe_failure_for_crash_when_orbit_needed() -> void:
	var g := [{"type": "outcome_is", "value": "orbit"}]
	var msg := GoalEvaluator.describe_failure(g, _result({"outcome": "crashed"}))
	assert_string_contains(msg.to_lower(), "ground")

func test_describe_failure_names_the_landing_miss() -> void:
	var g := [{"type": "land_in_zone", "center_deg": 20.0, "half_width_deg": 4.0}]
	var msg := GoalEvaluator.describe_failure(g, _result({"outcome": "crashed", "landing_angle_deg": 35.0}))
	assert_string_contains(msg.to_lower(), "far")

func test_describe_failure_is_empty_when_goals_pass() -> void:
	assert_eq(GoalEvaluator.describe_failure([{"type": "any"}], _result()), "")
