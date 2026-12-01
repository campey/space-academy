class_name LevelTemplates
extends RefCounted
## Makes varied, solvable, story-carrying levels for a skill, from a seed.
##
## Each template picks a reference solution first, then builds goal windows
## around it, so the reference always passes. make() re-checks that before it
## returns a level, and retries with a different draw if it ever does not.
## The same (skill, seed, hard) always gives the same level.

const SKILLS := ["gravity", "apoapsis", "orbit", "ellipse", "escape", "burns", "circularise", "adjust"]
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
			"circularise": lv = _circularise(rng, hard)
			"adjust": lv = _adjust(rng, hard)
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
	var short := rng.randf() < 0.5
	var pr: float
	var ra: float
	if short:
		# A short hop: the ground is nearly flat, so the parabola works.
		var v := rng.randf_range(430.0, 720.0)
		var elev := deg_to_rad(rng.randf_range(35.0, 55.0))
		pr = snappedf(v * cos(elev), 10.0)
		ra = snappedf(v * sin(elev), 10.0)
	else:
		pr = snappedf(rng.randf_range(1100.0, 1650.0), 10.0)
		ra = snappedf(rng.randf_range(450.0, 850.0), 10.0)
	if behind:
		pr = -pr
	var lv := {"control": "slingshot", "launch_radius": SURFACE, "max_speed": 1200.0 if short else 2100.0,
		"reference": {"prograde": pr, "radial": ra}}
	var probe := LevelSim.with_defaults(lv.merged({"goals": [{"type": "land_in_zone", "center_deg": 0.0, "half_width_deg": 5.0}]}))
	var res := LevelSim.evaluate_state(probe, LevelSim.start_pos(probe), LevelSim.velocity_from(pr, ra))
	if res.landing_angle_deg == null:
		return {}
	var angle := snappedf(res.landing_angle_deg, 0.1)
	if short and (absf(angle) < 2.5 or absf(angle) > 8.5):
		return {}
	if not short and (absf(angle) < 38.0 or absf(angle) > 110.0):
		return {}  # too close to camp to see, or nearly round the planet: draw again
	var km := maxi(roundi(absf(deg_to_rad(angle)) * PLANET / 1000.0), 1)
	var half := (0.9 if hard else 1.0) if short else (5.0 if hard else 6.0)
	lv["goals"] = [{"type": "land_in_zone", "center_deg": angle, "half_width_deg": half}]
	lv["prompt"] = "Land in the glowing zone."
	if behind:
		lv["story"] = {"text": "Field work done. Base is %d km behind you. Get home!" % km, "marker": "base"}
	else:
		var texts := [
			"A supply crate landed %d km out. Launch the rocket to reach it!",
			"The rover dropped a supply crate %d km away. Slingshot the rocket over to fetch it!",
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
		"The probe launch window is open. Launch the rocket fast enough to never come back.",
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


# ---- Circularise -----------------------------------------------------------------

## Start a little before an apsis of an elliptical orbit; burn there to round it.
## Timing matters: burning far from the apsis leaves the orbit stretched.
static func _circularise(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	var at_apoapsis := rng.randf() < 0.6
	var rp := snappedf(rng.randf_range(106000.0, 111000.0), 1000.0)
	var ra := snappedf(rng.randf_range(170000.0, 220000.0), 5000.0)
	var tau := snappedf(rng.randf_range(40.0, 60.0), 5.0)
	var r_burn := ra if at_apoapsis else rp
	var a := (rp + ra) * 0.5
	var v_at_apsis := sqrt(MU * (2.0 / r_burn - 1.0 / a))
	var dv := absf(sqrt(MU / r_burn) - v_at_apsis)
	var duration := snappedf(dv / BURN_ACCEL, 0.1)
	var lv := {"control": "burn", "burn_accel": BURN_ACCEL,
		"start": _apsis_start(rp, ra, at_apoapsis, tau),
		"reference": {"plan": [{"dir": "prograde" if at_apoapsis else "retrograde",
			"start": snappedf(tau - duration * 0.5, 0.01), "duration": duration}]}}
	var threshold := 0.03 if hard else 0.05
	lv["goals"] = [{"type": "eccentricity_below", "value": threshold}]
	lv["prompt"] = "Circularise: eccentricity under %.2f." % threshold
	if at_apoapsis:
		lv["story"] = {"text": "Match Burrow-1's neat circular orbit. Burn prograde at the high point.", "marker": "station"}
	else:
		lv["goals"].append({"type": "periapsis_alt_at_least", "value": 5000.0})
		lv["story"] = {"text": "Come in low: burn retrograde at the low point to park at the base's orbit.", "marker": "base"}
	return lv


## The state `tau` seconds before an apsis of the orbit with periapsis rp and
## apoapsis ra, in the burn game's frame (start above the planet, prograde to the right).
static func _apsis_start(rp: float, ra: float, at_apoapsis: bool, tau: float) -> Dictionary:
	var r := ra if at_apoapsis else rp
	var a := (rp + ra) * 0.5
	var pos := Vector2(0.0, -r)
	var vel := Vector2(sqrt(MU * (2.0 / r - 1.0 / a)), 0.0)
	var remaining := tau
	while remaining > 1e-6:
		var dt := minf(0.5, remaining)
		var s := OrbitMath.step(MU, pos, vel, -dt)  # time runs backwards
		pos = s.pos
		vel = s.vel
		remaining -= dt
	var ang := atan2(pos.x, -pos.y)
	var c := cos(ang)
	var sn := sin(ang)
	return {"radius": snappedf(pos.length(), 0.1),
		"prograde": snappedf(vel.x * c + vel.y * sn, 0.01),
		"radial": snappedf(-(-vel.x * sn + vel.y * c), 0.01)}


# ---- Adjust after launch -------------------------------------------------------------

## Launch with the slingshot, then fix the orbit with a burn. The launch alone is
## built to miss, so the burn is always needed.
static func _adjust(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	if rng.randf() < 0.5:
		return _adjust_nudge(rng, hard)
	return _adjust_transfer(rng, hard)


## A launch a little off target; a short burn right away trims the high point into a tight band.
static func _adjust_nudge(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	var target := snappedf(rng.randf_range(70000.0, 150000.0), 5000.0)
	var band := 3000.0 if hard else 4000.0
	var miss := band * rng.randf_range(1.7, 2.5) * (1.0 if rng.randf() < 0.5 else -1.0)
	var p0 := snappedf(_burn_speed(PLATFORM, PLANET + target + miss), 10.0)
	var lv := {"control": "slingshot_burn", "max_speed": 3000.0, "burn_accel": BURN_ACCEL}
	var launch_apo: float = _evaluate(lv.merged({"reference": {"prograde": p0, "radial": 0.0}}), [{"type": "any"}]).apoapsis_alt
	if absf(launch_apo - target) < band * 1.3:
		return {}  # the launch alone would pass: draw again
	var dv := _burn_speed(PLATFORM, PLANET + target) - p0
	lv["reference"] = {"prograde": p0, "radial": 0.0,
		"plan": [{"dir": "prograde" if dv > 0.0 else "retrograde", "start": 0.0, "duration": snappedf(absf(dv) / BURN_ACCEL, 0.1)}]}
	var lo := roundi((target - band) / 1000.0)
	var hi := roundi((target + band) / 1000.0)
	lv["goals"] = [{"type": "outcome_is", "value": "orbit"}, {"type": "apoapsis_alt_between", "min": target - band, "max": target + band}]
	lv["prompt"] = "Launch, then burn to put your high point between %d and %d km." % [lo, hi]
	lv["story"] = {"text": "Burrow-1 holds a tight orbit at %d km. Launch, then trim your orbit with a burn to match its height." % roundi(target / 1000.0), "marker": "station"}
	return lv


## A launch up to the station's height; at the top, burn to round the orbit.
static func _adjust_transfer(rng: RandomNumberGenerator, hard: bool) -> Dictionary:
	var target := snappedf(rng.randf_range(70000.0, 110000.0), 5000.0)
	var p0 := snappedf(_burn_speed(PLATFORM, PLANET + target), 10.0)
	var lv := {"control": "slingshot_burn", "max_speed": 3000.0, "burn_accel": BURN_ACCEL}
	var start := Vector2(0.0, -PLATFORM)
	var launch := Vector2(p0, 0.0)
	var el := OrbitMath.elements(MU, start, launch)
	if not el.bound:
		return {}
	var ra: float = el.apoapsis
	var a: float = el.semi_major_axis
	var half_period := PI * sqrt(a * a * a / MU)
	var dv := sqrt(MU / ra) - sqrt(MU * (2.0 / ra - 1.0 / a))
	var duration := snappedf(dv / BURN_ACCEL, 0.1)
	lv["reference"] = {"prograde": p0, "radial": 0.0,
		"plan": [{"dir": "prograde", "start": snappedf(half_period - duration * 0.5, 0.01), "duration": duration}]}
	var band := 6000.0 if hard else 8000.0
	var threshold := 0.04 if hard else 0.06
	lv["goals"] = [{"type": "outcome_is", "value": "orbit"}, {"type": "eccentricity_below", "value": threshold},
		{"type": "apoapsis_alt_between", "min": target - band, "max": target + band}]
	lv["prompt"] = "Launch to %d km, then circularise there: eccentricity under %.2f." % [roundi(target / 1000.0), threshold]
	lv["story"] = {"text": "Burrow-1 is in a round orbit at %d km. Launch up to it, then burn at the high point to join it." % roundi(target / 1000.0), "marker": "station"}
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
