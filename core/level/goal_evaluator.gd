class_name GoalEvaluator
extends RefCounted
## Checks a list of goals against a level result. Every goal must pass.
## A result is the Dictionary produced by LevelSim.evaluate_state.

const KNOWN_TYPES := [
	"any", "apoapsis_alt_at_least", "apoapsis_alt_between", "periapsis_alt_at_least",
	"periapsis_alt_between", "outcome_is", "eccentricity_below", "land_in_zone",
]


static func is_known_type(type: String) -> bool:
	return type in KNOWN_TYPES


static func check(goals: Array, result: Dictionary) -> bool:
	for goal in goals:
		if not _check_one(goal, result):
			return false
	return true


static func _check_one(goal: Dictionary, r: Dictionary) -> bool:
	match goal.get("type", ""):
		"any":
			return true
		"apoapsis_alt_at_least":
			return r.apoapsis_alt >= goal.value
		"apoapsis_alt_between":
			return r.apoapsis_alt >= goal.min and r.apoapsis_alt <= goal.max
		"periapsis_alt_at_least":
			return r.periapsis_alt >= goal.value
		"periapsis_alt_between":
			return r.periapsis_alt >= goal.min and r.periapsis_alt <= goal.max
		"outcome_is":
			return r.outcome == goal.value
		"eccentricity_below":
			return r.outcome == "orbit" and r.eccentricity < goal.value
		"land_in_zone":
			if r.landing_angle_deg == null:
				return false
			return absf(r.landing_angle_deg - goal.center_deg) <= goal.half_width_deg
	return false
