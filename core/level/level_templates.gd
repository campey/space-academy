class_name LevelTemplates
extends RefCounted
## Makes varied, solvable, story-carrying levels for a skill, from a seed.
##
## Each template picks a reference solution first, then builds goal windows
## around it, so the reference always passes. make() re-checks that before it
## returns a level, and retries with a different draw if it ever does not.
## The same (skill, seed, hard) always gives the same level.

const SKILLS := ["gravity", "apoapsis", "orbit", "ellipse", "escape", "burns"]
const PLANET := 100000.0
const MU := 4.0e11
const SURFACE := 100200.0
const PLATFORM := 120000.0
const BURN_ACCEL := 20.0


static func has_template(skill: String) -> bool:
	return skill in SKILLS


## A complete level (defaults applied). `hard` means no guide and tighter goals.
static func make(skill: String, seed_value: int, hard: bool = false) -> Dictionary:
	for attempt in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s:%d:%d" % [skill, seed_value, attempt])
		var lv: Dictionary
		match skill:
			"gravity": lv = _gravity(rng, hard)
			"apoapsis": lv = _apoapsis(rng, hard)
			"orbit": lv = _orbit(rng, hard)
			"ellipse": lv = _ellipse(rng, hard)
			"escape": lv = _escape(rng, hard)
			"burns": lv = _burns(rng, hard)
			_: lv = {}
		if lv.is_empty():
			continue
		lv["id"] = "%s_%d" % [skill, seed_value]
		lv["skill"] = skill
		lv["phase"] = "repack" if hard else "apply"
		lv["preview"] = "off" if hard else "fading"
		var full := LevelSim.with_defaults(lv)
		if GoalEvaluator.check(full.goals, LevelSim.evaluate_reference(full)):
			return full
	push_error("LevelTemplates: no solvable %s level for seed %d" % [skill, seed_value])
	return {}


# ---- Slingshot skills --------------------------------------------------------

static func _gravity(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	var behind := rng.randf() < 0.3
	var pr := snappedf(rng.randf_range(450.0, 1400.0), 10.0) * (-1.0 if behind else 1.0)
	var ra := snappedf(rng.randf_range(250.0, 700.0), 10.0)
	var lv := {"control": "slingshot", "launch_radius": SURFACE, "max_speed": 2000.0,
		"reference": {"prograde": pr, "radial": ra}}
	var probe := LevelSim.with_defaults(lv.merged({"goals": [{"type": "land_in_zone", "center_deg": 0.0, "half_width_deg": 5.0}]}))
	var res := LevelSim.evaluate_state(probe, LevelSim.start_pos(probe), LevelSim.velocity_from(pr, ra))
	if res.landing_angle_deg == null:
		return {}
	var angle := snappedf(res.landing_angle_deg, 0.1)
	var km := maxi(roundi(absf(deg_to_rad(angle)) * PLANET / 1000.0), 1)
	lv["goals"] = [{"type": "land_in_zone", "center_deg": angle, "half_width_deg": 4.0 if hard else 6.0}]
	lv["prompt"] = "Land in the glowing zone."
	if behind:
		lv["story"] = {"text": "Field work done. Base is %d km behind you. Get home!" % km, "marker": "base"}
	else:
		var texts := [
			"A supply crate landed %d km out. Launch the cadet to reach it!",
			"The rover is stuck %d km away. Throw the cadet over to fix it!",
			"Mission Control dropped a parcel %d km from camp. Fetch it!",
		]
		lv["story"] = {"text": texts[rng.randi() % texts.size()] % km, "marker": "crate"}
	return lv


static func _apoapsis(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	var q := snappedf(rng.randf_range(1000.0, 2250.0), 10.0)
	var lv := {"control": "slingshot", "launch_radius": SURFACE, "max_speed": 2400.0,
		"reference": {"prograde": 0.0, "radial": q}}
	var apo: float = _evaluate(lv, [{"type": "any"}]).apoapsis_alt
	var window := _band(apo, 0.9 if hard else 0.84, 1.1 if hard else 1.18)
	lv["goals"] = [{"type": "apoapsis_alt_between", "min": window[0], "max": window[1]}]
	lv["prompt"] = "Peak between %d and %d km." % [roundi(window[0] / 1000.0), roundi(window[1] / 1000.0)]
	var mid: float = (window[0] + window[1]) * 0.5
	var lo := roundi(window[0] / 1000.0)
	var hi := roundi(window[1] / 1000.0)
	if mid < 25000.0:
		lv["story"] = {"text": "The weather balloon drifts between %d and %d km. Get up there and wave!" % [lo, hi], "marker": "balloon"}
	elif mid < 55000.0:
		lv["story"] = {"text": "The relay antenna on the cloud tower needs a reboot, %d to %d km up." % [lo, hi], "marker": "antenna"}
	elif mid < 95000.0:
		lv["story"] = {"text": "Mission Control wants an aurora photo from %d to %d km up." % [lo, hi], "marker": "camera"}
	else:
		lv["story"] = {"text": "Plant a flag at the edge of space, %d to %d km up." % [lo, hi], "marker": "flag"}
	return lv


static func _orbit(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	var p := snappedf(rng.randf_range(1900.0, 2350.0), 10.0)
	var lv := {"control": "slingshot", "max_speed": 3000.0, "reference": {"prograde": p, "radial": 0.0}}
	var res := _evaluate(lv, [{"type": "any"}])
	if rng.randf() < 0.5:
		lv["goals"] = [{"type": "outcome_is", "value": "orbit"}, {"type": "periapsis_alt_at_least", "value": 15000.0}]
		lv["prompt"] = "Get into a stable orbit, low point above 15 km."
		lv["story"] = {"text": "Snap an orbit selfie with the planet behind you. Keep your low point above 15 km.", "marker": "camera"}
	else:
		var floor_km := maxi(int(floor(res.apoapsis_alt * (0.9 if hard else 0.85) / 5000.0)) * 5, 20)
		lv["goals"] = [{"type": "outcome_is", "value": "orbit"}, {"type": "apoapsis_alt_at_least", "value": float(floor_km) * 1000.0}]
		lv["prompt"] = "Orbit, and climb at least %d km at the highest point." % floor_km
		lv["story"] = {"text": "Burrow-1 orbits higher up. Loop out to at least %d km to wave at the crew." % floor_km, "marker": "station"}
	return lv


static func _ellipse(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	var p := snappedf(rng.randf_range(1950.0, 2250.0), 10.0)
	var lv := {"control": "slingshot", "max_speed": 3000.0, "reference": {"prograde": p, "radial": 0.0}}
	var apo: float = _evaluate(lv, [{"type": "any"}]).apoapsis_alt
	var window := _band(apo, 0.9 if hard else 0.8, 1.1 if hard else 1.25)
	lv["goals"] = [{"type": "apoapsis_alt_between", "min": window[0], "max": window[1]}, {"type": "periapsis_alt_at_least", "value": 15000.0}]
	var lo := roundi(window[0] / 1000.0)
	var hi := roundi(window[1] / 1000.0)
	lv["prompt"] = "Apoapsis %d to %d km, periapsis above 15 km." % [lo, hi]
	if apo > 140000.0:
		lv["story"] = {"text": "Burrow-1 swings out to %d to %d km. Reach its far point." % [lo, hi], "marker": "station"}
	else:
		lv["story"] = {"text": "Match the weather satellite: a high point %d to %d km up, low point clear." % [lo, hi], "marker": "satellite"}
	return lv


static func _escape(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	var p := snappedf(rng.randf_range(2650.0, 3100.0), 10.0)
	var lv := {"control": "slingshot", "max_speed": p + (150.0 if hard else 400.0),
		"reference": {"prograde": p, "radial": 0.0}, "goals": [{"type": "outcome_is", "value": "escaped"}]}
	lv["prompt"] = "Escape the planet."
	var texts := [
		"The probe launch window is open. Throw the cadet fast enough to never come back.",
		"A comet is passing. Leave the planet's pull to hitch a ride.",
		"Mission Control wants a deep-space pickup. Escape the planet.",
	]
	lv["story"] = {"text": texts[rng.randi() % texts.size()], "marker": "satellite"}
	return lv


# ---- Burn skill ----------------------------------------------------------------

static func _burns(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	var vc := OrbitMath.circular_speed(MU, PLATFORM)
	var lv := {"control": "burn", "burn_accel": BURN_ACCEL, "start": {"prograde": vc, "radial": 0.0}}
	if rng.randf() < 0.35:
		# Retrograde: drop the low point into a landing-approach band.
		var target := snappedf(rng.randf_range(5000.0, 13000.0), 1000.0)
		var width := 2000.0 if hard else 3000.0
		var dv := vc - _burn_speed(PLATFORM, PLANET + target)
		lv["reference"] = {"plan": [{"dir": "retrograde", "start": 0.0, "duration": snappedf(dv / BURN_ACCEL, 0.1)}]}
		lv["goals"] = [{"type": "outcome_is", "value": "orbit"}, {"type": "periapsis_alt_between", "min": target - width, "max": target + width}]
		lv["prompt"] = "Burn retrograde to drop your low point to %d to %d km." % [roundi((target - width) / 1000.0), roundi((target + width) / 1000.0)]
		lv["story"] = {"text": "Landing approach: burn retrograde to bring your low point down to %d to %d km." % [roundi((target - width) / 1000.0), roundi((target + width) / 1000.0)], "marker": "flag"}
	else:
		var target := snappedf(rng.randf_range(45000.0, 190000.0), 5000.0)
		var dv := _burn_speed(PLATFORM, PLANET + target) - vc
		var window := _band(target, 0.9 if hard else 0.86, 1.1 if hard else 1.15)
		lv["reference"] = {"plan": [{"dir": "prograde", "start": 0.0, "duration": snappedf(dv / BURN_ACCEL, 0.1)}]}
		lv["goals"] = [{"type": "outcome_is", "value": "orbit"}, {"type": "apoapsis_alt_between", "min": window[0], "max": window[1]}]
		var lo := roundi(window[0] / 1000.0)
		var hi := roundi(window[1] / 1000.0)
		lv["prompt"] = "Burn prograde to raise your apoapsis to %d to %d km." % [lo, hi]
		if target > 120000.0:
			lv["story"] = {"text": "Burrow-1 is parked at %d to %d km. Burn to rendezvous with it." % [lo, hi], "marker": "station"}
		else:
			lv["story"] = {"text": "The relay beacon sits at %d to %d km. Burn prograde to reach it." % [lo, hi], "marker": "satellite"}
	return lv


# ---- Helpers ---------------------------------------------------------------------

## Speed at the burn point (radius r) that gives an orbit with the other apsis at r2.
static func _burn_speed(r: float, r2: float) -> float:
	var a := (r + r2) * 0.5
	return sqrt(MU * (2.0 / r - 1.0 / a))


## Round a window around `value` out to whole 5 km steps, at least 10 km wide.
static func _band(value: float, lo_factor: float, hi_factor: float) -> Array:
	var lo := floorf(value * lo_factor / 5000.0) * 5000.0
	var hi := ceilf(value * hi_factor / 5000.0) * 5000.0
	if hi - lo < 10000.0:
		hi = lo + 10000.0
	return [maxf(lo, 5000.0), hi]


static func _evaluate(lv: Dictionary, goals: Array) -> Dictionary:
	var full := LevelSim.with_defaults(lv.merged({"goals": goals, "id": "probe", "phase": "apply", "prompt": "p"}))
	return LevelSim.evaluate_state(full, LevelSim.start_pos(full), LevelSim.velocity_from(full.reference.prograde, full.reference.radial))
