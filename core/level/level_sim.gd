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
}
const BURN_DT := 0.05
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
	if outcome == "crashed" and needs_landing_angle(level):
		landing = _landing_angle_deg(mu, radius, pos, vel)
	return {
		"outcome": outcome,
		"apoapsis_alt": el.apoapsis - radius,
		"periapsis_alt": el.periapsis - radius,
		"eccentricity": el.eccentricity,
		"landing_angle_deg": landing,
	}


## Applies burns (continuous thrust along or against the velocity) and returns
## the final { pos, vel }. plan: [{ dir: "prograde"|"retrograde", start, duration }]
static func simulate_burn(level: Dictionary, plan: Array) -> Dictionary:
	var mu: float = level.planet.mu
	var pos := start_pos(level)
	var vel := start_velocity(level)
	var accel: float = level.burn_accel
	var end_t := 0.0
	for b in plan:
		end_t = maxf(end_t, b.start + b.duration)
	var t := 0.0
	while t < end_t:
		var s := OrbitMath.step(mu, pos, vel, BURN_DT)
		pos = s.pos
		vel = s.vel
		for b in plan:
			if t >= b.start and t < b.start + b.duration:
				var sign := 1.0 if b.dir == "prograde" else -1.0
				vel += vel.normalized() * accel * sign * BURN_DT
		t += BURN_DT
	return {"pos": pos, "vel": vel}


## Result of the level's stored reference solution (used by tests).
static func evaluate_reference(level: Dictionary) -> Dictionary:
	var ref: Dictionary = level.reference
	if level.control == "burn":
		var end := simulate_burn(level, ref.plan)
		return evaluate_state(level, end.pos, end.vel)
	return evaluate_state(level, start_pos(level), velocity_from(ref.prograde, ref.radial))


static func _landing_angle_deg(mu: float, radius: float, pos: Vector2, vel: Vector2):
	var pts := OrbitMath.trajectory_points(mu, radius, pos, vel, LANDING_DT, LANDING_MAX_STEPS)
	var last := pts[pts.size() - 1]
	if last.length() > radius + 1.0:
		return null
	return rad_to_deg(pos.angle_to(last))
