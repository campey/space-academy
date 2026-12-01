class_name LevelSim
extends RefCounted
## Turns level data plus player input into a graded result.
##
## Frame: the planet is at the origin. The meerkat starts straight "above" it
## at (0, -launch_radius) in screen coordinates, so prograde is screen-right
## and radial (outward) is screen-up.

const DEFAULT_PLANET := {"radius": 100000.0, "mu": 4.0e11}
const LEVEL_DEFAULTS := {
	"launch_radius": 120000.0,
	"max_speed": 3000.0,
	"preview": "full",
	"stars": {"three": 1, "two": 3},
	"hint": "",
	"markers": true,
}
const WARP_TOPS := [4.0, 10.0, 20.0, 50.0, 100.0, 200.0, 500.0]
## At top warp one lap of the orbit should take about this many real seconds.
const TARGET_ORBIT_SECONDS := 10.0
const BURN_DT := 0.05
## Coasting steps are up to this many burn steps long (0.5 s).
const COAST_STEPS := 10
const LANDING_DT := 0.2
const LANDING_MAX_STEPS := 20000


static func with_defaults(level: Dictionary) -> Dictionary:
	var l := level.duplicate(true)
	for key in LEVEL_DEFAULTS:
		if not l.has(key):
			l[key] = LEVEL_DEFAULTS[key].duplicate(true) if LEVEL_DEFAULTS[key] is Dictionary else LEVEL_DEFAULTS[key]
	var planet := DEFAULT_PLANET.duplicate()
	planet.merge(l.get("planet", {}), true)
	l["planet"] = planet
	return l


static func start_pos(level: Dictionary) -> Vector2:
	return Vector2(0.0, -level.get("start", {}).get("radius", level.launch_radius))


static func velocity_from(prograde: float, radial: float) -> Vector2:
	return Vector2(prograde, -radial)


## Launch angle in degrees: 0 is straight forward along the horizon, 90 is
## straight up, 180 is straight backward, negative is into the ground. Range is (-180, 180].
static func launch_angle_deg(vel: Vector2) -> float:
	var a := rad_to_deg(atan2(-vel.y, vel.x))
	return 180.0 if is_equal_approx(a, -180.0) else a


static func start_velocity(level: Dictionary) -> Vector2:
	var s: Dictionary = level.get("start", {})
	return velocity_from(s.get("prograde", 0.0), s.get("radial", 0.0))


static func stars_for(level: Dictionary, attempts: int) -> int:
	if attempts <= level.stars.three:
		return 3
	if attempts <= level.stars.two:
		return 2
	return 1


static func needs_landing_angle(level: Dictionary) -> bool:
	for g in level.goals:
		if g.type == "land_in_zone":
			return true
	return false


static func evaluate_state(level: Dictionary, pos: Vector2, vel: Vector2) -> Dictionary:
	var mu: float = level.planet.mu
	var radius: float = level.planet.radius
	var el := OrbitMath.elements(mu, pos, vel)
	var outcome := OrbitMath.outcome(mu, radius, pos, vel)
	var landing = null
	var landing_distance = null
	if outcome == "crashed" and needs_landing_angle(level):
		landing = landing_angle_deg(mu, radius, pos, vel)
		if landing != null:
			landing_distance = deg_to_rad(landing) * radius
	return {
		"outcome": outcome,
		"apoapsis_alt": el.apoapsis - radius,
		"periapsis_alt": el.periapsis - radius,
		"eccentricity": el.eccentricity,
		"landing_angle_deg": landing,
		"landing_distance": landing_distance,
	}


## Applies burns (continuous thrust along or against the velocity) from the
## level's start state and returns the final { pos, vel }.
## plan: [{ dir: "prograde"|"retrograde", start, duration }]
static func simulate_burn(level: Dictionary, plan: Array) -> Dictionary:
	return simulate_burn_from(level, start_pos(level), start_velocity(level), plan)


## The same, from any state. While nothing is burning it coasts in bigger steps
## (up to COAST_STEPS fine steps at once), stopping exactly where the next burn starts.
static func simulate_burn_from(level: Dictionary, pos: Vector2, vel: Vector2, plan: Array) -> Dictionary:
	var mu: float = level.planet.mu
	var accel: float = level.burn_accel
	var end_t := 0.0
	for b in plan:
		end_t = maxf(end_t, b.start + b.duration)
	var steps := int(ceil(end_t / BURN_DT - 1e-6))
	var i := 0
	while i < steps:
		var t := i * BURN_DT
		var thrust := 0
		for b in plan:
			if t >= b.start and t < b.start + b.duration:
				thrust = 1 if b.dir == "prograde" else -1
		var k := 1
		if thrust == 0:
			var next_i := steps
			for b in plan:
				var bi := int(ceil(b.start / BURN_DT - 1e-9))
				if bi > i:
					next_i = mini(next_i, bi)
			k = clampi(next_i - i, 1, COAST_STEPS)
		var s := burn_step(mu, accel, pos, vel, thrust, BURN_DT * float(k))
		pos = s.pos
		vel = s.vel
		i += k
	return {"pos": pos, "vel": vel}


## Slingshot pull (screen pixels, drawn back) to launch velocity in m/s.
static func pull_to_velocity(pull: Vector2, max_pull: float, max_speed: float) -> Vector2:
	return -pull.limit_length(max_pull) / max_pull * max_speed


## One burn-game step: gravity, then thrust along (+1) or against (-1) the
## velocity, or none (0). Returns { pos, vel }.
static func burn_step(mu: float, accel: float, pos: Vector2, vel: Vector2, thrust: int, dt: float) -> Dictionary:
	var s := OrbitMath.step(mu, pos, vel, dt)
	var v: Vector2 = s.vel
	if thrust != 0:
		v += v.normalized() * accel * float(thrust) * dt
	return {"pos": s.pos, "vel": v}


## Result of the level's stored reference solution (used by tests).
static func evaluate_reference(level: Dictionary) -> Dictionary:
	var ref: Dictionary = level.reference
	if level.control == "slingshot_burn":
		var end := simulate_burn_from(level, start_pos(level), velocity_from(ref.prograde, ref.radial), ref.plan)
		return evaluate_state(level, end.pos, end.vel)
	if level.control == "burn":
		var end := simulate_burn(level, ref.plan)
		return evaluate_state(level, end.pos, end.vel)
	return evaluate_state(level, start_pos(level), velocity_from(ref.prograde, ref.radial))


## Orbital period in seconds of a state, or 0 if it is not a closed orbit.
static func orbit_period(mu: float, pos: Vector2, vel: Vector2) -> float:
	var el := OrbitMath.elements(mu, pos, vel)
	if not el.bound:
		return 0.0
	return TAU * sqrt(pow(el.semi_major_axis, 3.0) / mu)


## The state a level begins in: the start orbit for a burn level, or the
## reference launch for the slingshot kinds (used for sizing the view and the warp).
static func initial_state(level: Dictionary) -> Dictionary:
	if level.control == "burn":
		return {"pos": start_pos(level), "vel": start_velocity(level)}
	return {"pos": start_pos(level), "vel": velocity_from(level.reference.prograde, level.reference.radial)}


## Where the reference solution ends up after its burns.
static func _final_state(level: Dictionary) -> Dictionary:
	var first := initial_state(level)
	return simulate_burn_from(level, first.pos, first.vel, level.reference.plan)


## Period of the orbit a burn level starts on.
static func start_period(level: Dictionary) -> float:
	var first := initial_state(level)
	return orbit_period(level.planet.mu, first.pos, first.vel)


## The time-warp choices for a burn level: real time, then steps up to a top
## warp at which a lap of the (typical) orbit takes about ten real seconds.
## "warp_max" in the level data overrides the top.
static func warp_steps(level: Dictionary) -> Array:
	var top: float
	if level.has("warp_max"):
		top = float(level.warp_max)
	else:
		var t0 := start_period(level)
		var end := _final_state(level)
		var t1 := orbit_period(level.planet.mu, end.pos, end.vel)
		var period := sqrt(t0 * t1) if t0 > 0.0 and t1 > 0.0 else maxf(maxf(t0, t1), 400.0)
		top = _nearest_warp(period / TARGET_ORBIT_SECONDS)
	var steps: Array = [1.0]
	var mid := 0.0
	for w in WARP_TOPS:
		if w <= top / 4.0:
			mid = w
	if mid > 1.0:
		steps.append(mid)
	if top > 1.0:
		steps.append(top)
	return steps


static func _nearest_warp(raw: float) -> float:
	var best: float = WARP_TOPS[0]
	for w in WARP_TOPS:
		if absf(log(w / raw)) < absf(log(best / raw)):
			best = w
	return best


## Radius (metres from the planet centre) the camera should show for a level:
## the planet, the start, and the reference orbit's far point.
static func view_radius(level: Dictionary) -> float:
	var mu: float = level.planet.mu
	var radius: float = level.planet.radius
	var ext := maxf(radius * 2.0, start_pos(level).length() * 1.4)
	var states: Array = []
	var first := initial_state(level)
	states.append([first.pos, first.vel])
	if level.control != "slingshot":
		var end := _final_state(level)
		states.append([end.pos, end.vel])
	for st in states:
		var el := OrbitMath.elements(mu, st[0], st[1])
		ext = maxf(ext, el.apoapsis * 1.15 if el.bound else radius * 3.5)
	return ext


## What the camera shows: { center (world metres), radius (metres) }. A short hop
## from the surface gets a close-up of the ground it flies over; everything else
## shows the whole planet.
static func view_frame(level: Dictionary) -> Dictionary:
	var hop := local_hop_angle(level)
	if is_nan(hop):
		return {"center": Vector2.ZERO, "radius": view_radius(level)}
	var radius: float = level.planet.radius
	var start := start_pos(level)
	var phi := deg_to_rad(hop)
	var land := Vector2(sin(phi), -cos(phi)) * radius
	var first := initial_state(level)
	var el := OrbitMath.elements(level.planet.mu, first.pos, first.vel)
	var peak := maxf(float(el.apoapsis) - radius, 0.0) if el.bound else 0.0
	var mid := (start + land) * 0.5
	var centre := mid + mid.normalized() * peak * 0.45
	var half := maxf(start.distance_to(land) * 0.8, maxf(peak * 1.4, 9000.0))
	return {"center": centre, "radius": half}


## For a short hop from the surface (a landing zone, or a free throw, within 15°
## of the start), the angle it lands at; otherwise NAN.
static func local_hop_angle(level: Dictionary) -> float:
	if level.control != "slingshot":
		return NAN
	if start_pos(level).length() > float(level.planet.radius) + 5000.0:
		return NAN
	for g in level.goals:
		if g.type == "land_in_zone":
			return float(g.center_deg) if absf(g.center_deg) <= 15.0 else NAN
	var types: Array = level.goals.map(func(g): return g.type)
	if types != ["any"]:
		return NAN
	var first := initial_state(level)
	var land = landing_angle_deg(level.planet.mu, level.planet.radius, first.pos, first.vel)
	if land == null or absf(land) > 15.0:
		return NAN
	return float(land)


## Degrees clockwise from the launch point where a flight meets the ground, or null.
static func landing_angle_deg(mu: float, radius: float, pos: Vector2, vel: Vector2):
	var pts := OrbitMath.trajectory_points(mu, radius, pos, vel, LANDING_DT, LANDING_MAX_STEPS)
	var last := pts[pts.size() - 1]
	if last.length() > radius + 1.0:
		return null
	return rad_to_deg(pos.angle_to(last))
