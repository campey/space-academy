class_name MissionMaths
extends RefCounted
## The maths behind each mission, shown to the player as a recipe: the given
## numbers, the formula steps, the numbers plugged in, and the answer. Guided
## levels show everything (and the answer); harder ones hide the answer, then
## the plugged-in numbers. The formulas are exact for this game's physics, so a
## learner who works the answer out and types it into the flight computer will
## succeed first time.


## How much of the recipe a level shows: everything, no answer, or formulas only.
static func mode_for(level: Dictionary) -> String:
	match level.get("phase", "apply"):
		"play":
			return "live"
		"repack":
			return "formula"
	return "substitute"


## { title, given: [String], steps: [{formula, plug, value}], answer, needed }
## `needed` holds the exact inputs: speed (m/s) and angle (degrees up from
## forwards) for a launch; burn_seconds, dir and centred for a burn.
static func recipe(level: Dictionary) -> Dictionary:
	var kind := _kind(level)
	match kind:
		"landing":
			return _landing(level)
		"straight_up":
			return _straight_up(level)
		"sideways":
			return _sideways(level)
		"escape":
			return _escape(level)
		"raise":
			return _burn_to_band(level)
		"circularise":
			return _circularise(level)
		"nudge":
			return _nudge(level)
		"transfer":
			return _transfer(level)
		"burn_free":
			return _burn_free(level)
	return _throw_free(level)


## The lines to show for a mode ("live", "substitute" or "formula").
static func lines(r: Dictionary, mode: String) -> Array:
	var out: Array = [r.title]
	for g in r.given:
		out.append(g)
	if r.needed.has("speed"):
		out.append("v is your launch Δv: you start at rest, so the kick is your launch speed")
	for i in r.steps.size():
		var st: Dictionary = r.steps[i]
		out.append(st.formula)
		if mode == "formula":
			continue
		var line := ""
		if st.plug != "" and st.plug != st.formula:
			line = "   " + st.plug
		if mode == "live" and st.value != "":
			line = (line if line != "" else "  ") + " = " + st.value
		if line != "":
			out.append(line)
	match mode:
		"live":
			out.append(r.answer)
		"substitute":
			if not r.needed.is_empty():
				out.append("Answer = ?  Work it out, then type it into the flight computer.")
		"formula":
			if not r.needed.is_empty():
				out.append("Plug in the numbers above and work it out.")
	return out


## While aiming in a guided level: what the current aim would do.
static func live_line(level: Dictionary, vel: Vector2) -> String:
	if vel.length() < 1.0:
		return ""
	var kind := _kind(level)
	if kind == "landing" or (kind == "throw_free" and level.get("launch_radius", 0.0) < 101000.0):
		var radius_m: float = level.planet.radius
		var g: float = level.planet.mu / (radius_m * radius_m)
		var psi := atan2(-vel.y, absf(vel.x))
		var flat_km := vel.length_squared() * sin(2.0 * psi) / g / 1000.0
		var phi := landing_angle_deg(level, vel)
		if is_nan(phi):
			return "Your aim: flat maths says %s, but it is too fast to come down (it would orbit)" % _km(flat_km * 1000.0)
		var round_km := absf(deg_to_rad(phi)) * radius_m / 1000.0
		if absf(psi) > deg_to_rad(80.0):
			# Nearly straight up: how far it lands says little, how high it goes says a lot.
			var el_up := OrbitMath.elements(level.planet.mu, LevelSim.start_pos(level), vel)
			return "Your aim: up to %s, landing %s away" % [_km(el_up.apoapsis - radius_m), _km(flat_km * 1000.0)]
		if absf(phi) < FLAT_LIMIT_DEG:
			return "Your aim: flat-ground maths says it lands %s away" % _km(flat_km * 1000.0)
		return "Your aim: flat maths says %s, the round planet says %s" % [_km(flat_km * 1000.0), _km(round_km * 1000.0)]
	var radius: float = level.planet.radius
	var el := OrbitMath.elements(level.planet.mu, LevelSim.start_pos(level), vel)
	if not el.bound:
		return "Your aim: fast enough to escape"
	var lo: float = el.periapsis - radius
	if lo < 0.0:
		return "Your aim peaks at %s, then comes back down" % _km(el.apoapsis - radius)
	return "Your aim: highest %s, lowest %s" % [_km(el.apoapsis - radius), _km(lo)]


## Where a throw lands, from the round-planet range formula (degrees round the
## planet, negative behind). NAN if it is too fast to come down.
static func landing_angle_deg(level: Dictionary, vel: Vector2) -> float:
	var mu: float = level.planet.mu
	var r := LevelSim.start_pos(level).length()
	var v := vel.length()
	var psi := atan2(-vel.y, absf(vel.x))
	var nu := v * v * r / mu
	var den := 1.0 - nu * cos(psi) * cos(psi)
	if den <= 0.0:
		return NAN
	var phi := rad_to_deg(2.0 * atan2(nu * sin(psi) * cos(psi), den))
	return -phi if vel.x < 0.0 else phi


# ---- Recipes ---------------------------------------------------------------------

## Throws from below this many degrees round the planet use flat-ground maths.
const FLAT_LIMIT_DEG := 9.0


static func _landing(lv: Dictionary) -> Dictionary:
	var mu: float = lv.planet.mu
	var radius: float = lv.planet.radius
	var g := mu / (radius * radius)
	var r := LevelSim.start_pos(lv).length()
	var centre: float = _goal(lv, "land_in_zone").center_deg
	var phi := absf(centre)
	var d := deg_to_rad(phi) * radius
	var angle := 45.0 if centre >= 0.0 else 135.0
	var way := "(forwards)" if centre >= 0.0 else "(backwards)"
	var v_flat := sqrt(g * d)
	var flat_step := {"formula": "at θ = 45°:  v = √(g × d)", "plug": "v = √(%s × %s)" % [_n(g), _n(d)], "value": "%s m/s" % _n(v_flat)}
	var givens: Array = ["Gravity at the surface: g = μ / R² = %s m/s²" % _n(g), "Target: d = %s m along the ground" % _n(d)]
	if phi < FLAT_LIMIT_DEG:
		# Early-ballistics maths: over a short hop the ground is nearly flat.
		return {
			"title": "Mission maths: a short hop over flat ground",
			"given": givens,
			"steps": [{"formula": "d = v² × sin(2θ) / g", "plug": "", "value": ""}, flat_step],
			"answer": "Answer: launch with Δv = %s m/s, aimed %d° %s" % [_n(v_flat), roundi(angle), way],
			"needed": {"speed": v_flat, "angle": angle},
		}
	# A long throw: the planet curves away underneath, so flat maths lands too far.
	var t := tan(deg_to_rad(phi) * 0.5)
	var nu := 2.0 * t / (1.0 + t)
	var v := sqrt(nu * mu / r)
	var flat_vel := LevelSim.velocity_from(v_flat * cos(deg_to_rad(45.0)), v_flat * sin(deg_to_rad(45.0)))
	var flat_lands := landing_angle_deg(lv, flat_vel)
	var miss_km := (deg_to_rad(flat_lands - phi) * radius / 1000.0) if not is_nan(flat_lands) else INF
	flat_step.formula = "Flat-ground guess:  v = √(g × d)"
	flat_step.value = "%s m/s, which lands %s" % [_n(v_flat), ("%d km too far" % roundi(miss_km)) if not is_inf(miss_km) else "in orbit"]
	return {
		"title": "Mission maths: a long launch round a curved planet",
		"given": _planet_givens(lv) + givens + ["Start: r = %s m,  Φ = %s° round the planet" % [_n(r), _f(phi, 1)]],
		"steps": [
			flat_step,
			{"formula": "Round planet:  t = tan(Φ / 2)", "plug": "t = tan(%s° / 2)" % _f(phi, 1), "value": _f(t, 3)},
			{"formula": "ν = 2t / (1 + t)", "plug": "", "value": _f(nu, 3)},
			{"formula": "v = √(ν × μ / r)", "plug": "v = √(ν × %s / %s)" % [_sci(mu), _n(r)], "value": "%s m/s" % _n(v)},
		],
		"answer": "Answer: launch with Δv = %s m/s, aimed %d° %s. The flat guess would miss by %d km." % [_n(v), roundi(angle), way, roundi(absf(miss_km)) if not is_inf(miss_km) else 999],
		"needed": {"speed": v, "angle": angle},
		"flat_miss_km": miss_km,
	}


static func _straight_up(lv: Dictionary) -> Dictionary:
	var mu: float = lv.planet.mu
	var radius: float = lv.planet.radius
	var r := LevelSim.start_pos(lv).length()
	var h := _target_apoapsis_alt(lv)
	var v := sqrt(2.0 * mu * (1.0 / r - 1.0 / (radius + h)))
	return {
		"title": "Mission maths: how much Δv to go straight up",
		"given": _planet_givens(lv) + ["Start: r = %s m" % _n(r), "Target height: h = %s m" % _n(h)],
		"steps": [
			{"formula": "v = √(2μ × (1/r − 1/(R + h)))",
			 "plug": "v = √(2 × %s × (1/%s − 1/(%s + %s)))" % [_sci(mu), _n(r), _n(radius), _n(h)],
			 "value": "%s m/s" % _n(v)},
		],
		"answer": "Answer: launch straight up (90°) with Δv = %s m/s" % _n(v),
		"needed": {"speed": v, "angle": 90.0},
	}


static func _sideways(lv: Dictionary) -> Dictionary:
	var mu: float = lv.planet.mu
	var radius: float = lv.planet.radius
	var r := LevelSim.start_pos(lv).length()
	var has_height := _goal(lv, "apoapsis_alt_between") != {} or _goal(lv, "apoapsis_alt_at_least") != {}
	if not has_height:
		var vc := sqrt(mu / r)
		return {
			"title": "Mission maths: the speed of a circular orbit",
			"given": _planet_givens(lv) + ["Start: r = %s m" % _n(r)],
			"steps": [{"formula": "v_c = √(μ / r)", "plug": "v_c = √(%s / %s)" % [_sci(mu), _n(r)], "value": "%s m/s" % _n(vc)}],
			"answer": "Answer: launch sideways (0°) with a little more than %s m/s of Δv, say %s m/s" % [_n(vc), _n(vc * 1.02)],
			"needed": {"speed": vc * 1.02, "angle": 0.0},
		}
	var ra := radius + _target_apoapsis_alt(lv)
	var v := _vis_viva(mu, r, ra)
	return {
		"title": "Mission maths: launch sideways to reach a height",
		"given": _planet_givens(lv) + ["Start (low point): r = %s m" % _n(r), "Target high point: r_a = %s m" % _n(ra)],
		"steps": [
			{"formula": "v = √(2μ × r_a / (r × (r + r_a)))",
			 "plug": "v = √(2 × %s × %s / (%s × (%s + %s)))" % [_sci(mu), _n(ra), _n(r), _n(r), _n(ra)],
			 "value": "%s m/s" % _n(v)},
		],
		"answer": "Answer: launch sideways (0°) with Δv = %s m/s" % _n(v),
		"needed": {"speed": v, "angle": 0.0},
	}


static func _escape(lv: Dictionary) -> Dictionary:
	var mu: float = lv.planet.mu
	var r := LevelSim.start_pos(lv).length()
	var ve := sqrt(2.0 * mu / r)
	return {
		"title": "Mission maths: escape velocity",
		"given": _planet_givens(lv) + ["Start: r = %s m" % _n(r)],
		"steps": [{"formula": "v_esc = √(2μ / r)", "plug": "v_esc = √(2 × %s / %s)" % [_sci(mu), _n(r)], "value": "%s m/s" % _n(ve)}],
		"answer": "Answer: launch with more than %s m/s of Δv, say %s m/s" % [_n(ve), _n(ve * 1.03)],
		"needed": {"speed": ve * 1.03, "angle": 0.0},
	}


static func _burn_to_band(lv: Dictionary) -> Dictionary:
	var mu: float = lv.planet.mu
	var radius: float = lv.planet.radius
	var accel: float = lv.burn_accel
	var pos := LevelSim.start_pos(lv)
	var r := pos.length()
	var v_now := LevelSim.start_velocity(lv).length()
	var lower := _goal(lv, "periapsis_alt_between") != {}
	var other := radius + (_mid(_goal(lv, "periapsis_alt_between")) if lower else _target_apoapsis_alt(lv))
	var v_new := _vis_viva(mu, r, other)
	var dv := absf(v_new - v_now)
	var t := dv / accel
	var dir := "retrograde" if lower else "prograde"
	var sym := "r_p" if lower else "r_a"
	return {
		"title": "Mission maths: how long to burn",
		"given": _planet_givens(lv) + ["Now: r = %s m, v_now = %s m/s" % [_n(r), _n(v_now)],
			"Target %s point: %s = %s m" % ["low" if lower else "high", sym, _n(other)], "Engine: A = %s m/s²" % _n(accel)],
		"steps": [
			{"formula": "v_new = √(2μ × %s / (r × (r + %s)))" % [sym, sym],
			 "plug": "v_new = √(2 × %s × %s / (%s × (%s + %s)))" % [_sci(mu), _n(other), _n(r), _n(r), _n(other)],
			 "value": "%s m/s" % _n(v_new)},
			{"formula": "Δv = %s" % ("v_now − v_new" if lower else "v_new − v_now"),
			 "plug": "Δv = %s" % (("%s − v_new" % _n(v_now)) if lower else ("v_new − %s" % _n(v_now))), "value": "%s m/s" % _n(dv)},
			{"formula": "t = Δv / A", "plug": "t = Δv / %s" % _n(accel), "value": "%s s" % _f(t, 1)},
		],
		"answer": "Answer: burn %s for %s s, straight away" % [dir, _f(t, 1)],
		"needed": {"burn_seconds": t, "dir": dir},
	}


static func _circularise(lv: Dictionary) -> Dictionary:
	var mu: float = lv.planet.mu
	var accel: float = lv.burn_accel
	var el := OrbitMath.elements(mu, LevelSim.start_pos(lv), LevelSim.start_velocity(lv))
	var rp: float = el.periapsis
	var ra: float = el.apoapsis
	var at_high: bool = lv.reference.plan[0].dir == "prograde"
	var r := ra if at_high else rp
	var a := (rp + ra) * 0.5
	var v_apsis := sqrt(mu * (2.0 / r - 1.0 / a))
	var v_circle := sqrt(mu / r)
	var dv := absf(v_circle - v_apsis)
	var t := dv / accel
	var dir := "prograde" if at_high else "retrograde"
	var where := "high point" if at_high else "low point"
	return {
		"title": "Mission maths: round the orbit at the %s" % where,
		"given": _planet_givens(lv) + ["Low point: r_p = %s m, high point: r_a = %s m" % [_n(rp), _n(ra)],
			"Burn at the %s: r = %s m" % [where, _n(r)], "Engine: A = %s m/s²" % _n(accel)],
		"steps": [
			{"formula": "a = (r_p + r_a) / 2", "plug": "a = (%s + %s) / 2" % [_n(rp), _n(ra)], "value": "%s m" % _n(a)},
			{"formula": "v = √(μ × (2/r − 1/a))", "plug": "v = √(%s × (2/%s − 1/a))" % [_sci(mu), _n(r)], "value": "%s m/s" % _n(v_apsis)},
			{"formula": "v_c = √(μ / r)", "plug": "v_c = √(%s / %s)" % [_sci(mu), _n(r)], "value": "%s m/s" % _n(v_circle)},
			{"formula": "Δv = |v_c − v|,  t = Δv / A", "plug": "t = Δv / %s" % _n(accel), "value": "%s s" % _f(t, 1)},
		],
		"answer": "Answer: at the %s, burn %s for %s s (start %s s before it)" % [where, dir, _f(t, 1), _f(t * 0.5, 1)],
		"needed": {"burn_seconds": t, "dir": dir, "centred": true},
	}


static func _nudge(lv: Dictionary) -> Dictionary:
	var r := _sideways(lv)
	r.title = "Mission maths: launch straight onto the target height"
	r.answer = r.answer + ", then press Check orbit"
	return r


static func _transfer(lv: Dictionary) -> Dictionary:
	var mu: float = lv.planet.mu
	var radius: float = lv.planet.radius
	var accel: float = lv.burn_accel
	var r := LevelSim.start_pos(lv).length()
	var ra := radius + _target_apoapsis_alt(lv)
	var v_launch := _vis_viva(mu, r, ra)
	var a := (r + ra) * 0.5
	var v_top := sqrt(mu * (2.0 / ra - 1.0 / a))
	var dv := sqrt(mu / ra) - v_top
	var t := dv / accel
	return {
		"title": "Mission maths: launch up to the station, then round off",
		"given": _planet_givens(lv) + ["Start (low point): r = %s m" % _n(r), "Station height: r_a = %s m" % _n(ra), "Engine: A = %s m/s²" % _n(accel)],
		"steps": [
			{"formula": "1. v = √(2μ × r_a / (r × (r + r_a)))",
			 "plug": "v = √(2 × %s × %s / (%s × (%s + %s)))" % [_sci(mu), _n(ra), _n(r), _n(r), _n(ra)], "value": "%s m/s" % _n(v_launch)},
			{"formula": "2. at the top: a = (r + r_a) / 2,  v_top = √(μ × (2/r_a − 1/a))", "plug": "", "value": "%s m/s" % _n(v_top)},
			{"formula": "3. Δv = √(μ / r_a) − v_top,  t = Δv / A", "plug": "t = Δv / %s" % _n(accel), "value": "%s s" % _f(t, 1)},
		],
		"answer": "Answer: launch sideways with Δv = %s m/s, then at the high point burn prograde for %s s" % [_n(v_launch), _f(t, 1)],
		"needed": {"speed": v_launch, "angle": 0.0, "burn_seconds": t, "dir": "prograde", "centred": true},
	}


static func _throw_free(lv: Dictionary) -> Dictionary:
	return {
		"title": "Mission maths: speed and angle",
		"given": _planet_givens(lv) + ["Start: r = %s m" % _n(LevelSim.start_pos(lv).length())],
		"steps": [
			{"formula": "sideways speed = v × cos θ", "plug": "", "value": ""},
			{"formula": "upward speed = v × sin θ", "plug": "", "value": ""},
		],
		"answer": "No target here: try different Δv and angles and watch the numbers.",
		"needed": {},
	}


static func _burn_free(lv: Dictionary) -> Dictionary:
	var accel: float = lv.get("burn_accel", 20.0)
	return {
		"title": "Mission maths: what a burn does",
		"given": _planet_givens(lv) + ["Engine: A = %s m/s²" % _n(accel)],
		"steps": [{"formula": "Δv = A × t", "plug": "Δv = %s × t" % _n(accel), "value": ""}],
		"answer": "No target here: each 1 s of burn spends %s m/s of Δv." % _n(accel),
		"needed": {},
	}


# ---- Helpers ---------------------------------------------------------------------

static func _kind(lv: Dictionary) -> String:
	var types: Array = lv.goals.map(func(g): return g.type)
	var orbit_needed: bool = "periapsis_alt_at_least" in types or _goal(lv, "outcome_is").get("value", "") == "orbit"
	var height: bool = "apoapsis_alt_between" in types or "apoapsis_alt_at_least" in types
	match lv.control:
		"slingshot":
			if "land_in_zone" in types:
				return "landing"
			if _goal(lv, "outcome_is").get("value", "") == "escaped":
				return "escape"
			if height and not orbit_needed:
				return "straight_up"
			if height or orbit_needed:
				return "sideways"
			return "throw_free"
		"slingshot_burn":
			if "eccentricity_below" in types:
				return "transfer"
			if height:
				return "nudge"
			return "burn_free"
	if "eccentricity_below" in types:
		return "circularise"
	if height or "periapsis_alt_between" in types:
		return "raise"
	return "burn_free"


static func _goal(lv: Dictionary, type: String) -> Dictionary:
	for g in lv.goals:
		if g.type == type:
			return g
	return {}


static func _mid(g: Dictionary) -> float:
	return (float(g.min) + float(g.max)) * 0.5


## A height comfortably inside the level's apoapsis goal.
static func _target_apoapsis_alt(lv: Dictionary) -> float:
	var between := _goal(lv, "apoapsis_alt_between")
	if between != {}:
		return _mid(between)
	var at_least := _goal(lv, "apoapsis_alt_at_least")
	if at_least != {}:
		return float(at_least.value) + maxf(5000.0, float(at_least.value) * 0.1)
	return 0.0


## Speed at radius r for an orbit whose other apsis is at r2.
static func _vis_viva(mu: float, r: float, r2: float) -> float:
	return sqrt(2.0 * mu * r2 / (r * (r + r2)))


static func _planet_givens(lv: Dictionary) -> Array:
	return ["Planet: R = %s m,  μ = %s m³/s²" % [_n(lv.planet.radius), _sci(lv.planet.mu)]]


## 100200 -> "100 200" (spaces between thousands, as in science).
static func _n(x: float) -> String:
	var digits := str(absi(roundi(x)))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += " "
		out += digits[i]
	return ("−" if roundi(x) < 0 else "") + out


static func _f(x: float, places: int) -> String:
	return ("%." + str(places) + "f") % x


static func _km(m: float) -> String:
	if absf(m) < 20000.0:
		return "%.1f km" % (m / 1000.0)
	return "%d km" % roundi(m / 1000.0)


## 4.0e11 -> "4.0×10¹¹".
static func _sci(x: float) -> String:
	var e := int(floor(log(x) / log(10.0)))
	var mant := x / pow(10.0, e)
	var sup := {"0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹"}
	var es := ""
	for ch in str(e):
		es += sup[ch]
	return "%.1f×10%s" % [mant, es]
