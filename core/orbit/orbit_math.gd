class_name OrbitMath
extends RefCounted
## Pure two-body orbit maths. No scene nodes, no globals.
## Units: metres, seconds, mu in m^3/s^2. The planet sits at the origin.

static func circular_speed(mu: float, r: float) -> float:
	return sqrt(mu / r)


static func escape_speed(mu: float, r: float) -> float:
	return sqrt(2.0 * mu / r)


static func specific_energy(mu: float, pos: Vector2, vel: Vector2) -> float:
	return 0.5 * vel.length_squared() - mu / pos.length()


## Orbital elements from a state vector.
## Returns { bound, eccentricity, apoapsis, periapsis, semi_major_axis }.
## Radii are measured from the planet's centre. Apoapsis is INF when unbound.
static func elements(mu: float, pos: Vector2, vel: Vector2) -> Dictionary:
	var r := pos.length()
	var v2 := vel.length_squared()
	var energy := 0.5 * v2 - mu / r
	var e_vec := ((v2 - mu / r) * pos - pos.dot(vel) * vel) / mu
	var e := e_vec.length()
	if energy < 0.0:
		var a := -mu / (2.0 * energy)
		return {
			"bound": true,
			"eccentricity": e,
			"semi_major_axis": a,
			"apoapsis": a * (1.0 + e),
			# Rounding can push a radial orbit's periapsis a hair below zero.
			"periapsis": maxf(a * (1.0 - e), 0.0),
		}
	var h := pos.cross(vel)
	var p := h * h / mu
	return {
		"bound": false,
		"eccentricity": e,
		"semi_major_axis": INF,
		"apoapsis": INF,
		"periapsis": p / (1.0 + e),
	}


## "crashed", "orbit" or "escaped" for a state vector around a planet.
static func outcome(mu: float, planet_radius: float, pos: Vector2, vel: Vector2) -> String:
	var el := elements(mu, pos, vel)
	if el.bound:
		return "crashed" if el.periapsis < planet_radius else "orbit"
	# Unbound: it escapes unless it is heading inward and passes through the planet.
	if pos.dot(vel) < 0.0 and el.periapsis < planet_radius:
		return "crashed"
	return "escaped"


## One velocity-Verlet step. Returns { pos, vel }.
static func step(mu: float, pos: Vector2, vel: Vector2, dt: float) -> Dictionary:
	var a0 := _accel(mu, pos)
	var new_pos := pos + vel * dt + 0.5 * a0 * dt * dt
	var a1 := _accel(mu, new_pos)
	var new_vel := vel + 0.5 * (a0 + a1) * dt
	return {"pos": new_pos, "vel": new_vel}


## Points along the flight path for the preview. Stops (with the last point
## clamped onto the surface) when the path reaches the planet.
static func trajectory_points(
	mu: float, planet_radius: float, pos: Vector2, vel: Vector2, dt: float, max_steps: int
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(pos)
	for i in max_steps:
		var s := step(mu, pos, vel, dt)
		pos = s.pos
		vel = s.vel
		if pos.length() <= planet_radius:
			pts.append(pos.normalized() * planet_radius)
			return pts
		pts.append(pos)
	return pts


static func _accel(mu: float, pos: Vector2) -> Vector2:
	var r := pos.length()
	return -mu * pos / (r * r * r)
