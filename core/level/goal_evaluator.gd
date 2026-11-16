class_name GoalEvaluator
extends RefCounted
## Checks a list of goals against a level result. Every goal must pass.
## A result is the Dictionary produced by LevelSim.evaluate_state.

## Required fields for each goal type. The single source of truth for what a
## goal can be: the lesson validator reads this too.
const FIELDS := {
	"any": [],
	"apoapsis_alt_at_least": ["value"],
	"apoapsis_alt_between": ["min", "max"],
	"periapsis_alt_at_least": ["value"],
	"periapsis_alt_between": ["min", "max"],
	"outcome_is": ["value"],
	"eccentricity_below": ["value"],
	"land_in_zone": ["center_deg", "half_width_deg"],
}


static func is_known_type(type: String) -> bool:
	return FIELDS.has(type)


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


## A short, plain-language reason for the first goal that failed, or "" if all pass.
static func describe_failure(goals: Array, r: Dictionary) -> String:
	for goal in goals:
		if _check_one(goal, r):
			continue
		match goal.type:
			"apoapsis_alt_at_least":
				return "Your highest point was %s. Aim for at least %s." % [km(r.apoapsis_alt), km(goal.value)]
			"apoapsis_alt_between":
				return "Your highest point was %s. Aim for %s to %s." % [km(r.apoapsis_alt), km(goal.min), km(goal.max)]
			"periapsis_alt_at_least":
				return "Your lowest point was %s. Keep it above %s." % [km(r.periapsis_alt), km(goal.value)]
			"periapsis_alt_between":
				return "Your lowest point was %s. Aim for %s to %s." % [km(r.periapsis_alt), km(goal.min), km(goal.max)]
			"outcome_is":
				return _outcome_hint(goal.value, r.outcome)
			"eccentricity_below":
				if r.outcome != "orbit":
					return _outcome_hint("orbit", r.outcome)
				return "The orbit is still stretched (eccentricity %.3f). Get it under %.2f." % [r.eccentricity, goal.value]
			"land_in_zone":
				if r.landing_angle_deg == null:
					return "Land on the planet, inside the glowing zone."
				var off: float = r.landing_angle_deg - goal.center_deg
				return "You landed too far %s of the zone." % ("ahead" if off > 0.0 else "behind")
	return ""


## Metres as a short kilometre string, e.g. "41 km".
static func km(metres: float) -> String:
	if is_inf(metres):
		return "unbounded"
	return "%d km" % roundi(metres / 1000.0)


static func _outcome_hint(wanted: String, got: String) -> String:
	if got == "crashed":
		return "The meerkat hit the ground. Add more sideways speed so it keeps missing the planet."
	if got == "escaped" and wanted != "escaped":
		return "Too fast: the meerkat left the planet for good. Ease off."
	if got == "orbit" and wanted == "escaped":
		return "Still in orbit. You need more speed to escape."
	return "That is not the %s we are after. Try again." % wanted
