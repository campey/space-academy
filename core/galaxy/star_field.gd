class_name StarField
extends RefCounted
## Deterministic star layers and floating objects for the galaxy background.
## Positions are in the unit square; the background scales them to the screen.

const LAYERS := [
	{"depth": 0.15, "count": 90, "min": 0.8, "max": 1.4},
	{"depth": 0.35, "count": 55, "min": 1.3, "max": 2.1},
	{"depth": 0.6, "count": 28, "min": 2.0, "max": 3.2},
]
const KINDS := ["planet", "ringed", "moon", "asteroid", "comet", "satellite", "station", "asteroid"]


## Returns [{ depth, stars: PackedVector3Array(x, y, size) }] from far to near.
static func layers(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	for spec in LAYERS:
		var stars := PackedVector3Array()
		for i in int(spec.count):
			stars.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(spec.min, spec.max)))
		out.append({"depth": spec.depth, "stars": stars})
	return out


## Floating things: { kind, pos (unit square), depth, size (px), drift (px/s),
## spin (rad/s), phase, hue }.
static func objects(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1000
	var out: Array = []
	for i in KINDS.size():
		var depth := rng.randf_range(0.2, 0.8)
		out.append({
			"kind": KINDS[i],
			"pos": Vector2(rng.randf(), rng.randf()),
			"depth": depth,
			"size": lerpf(18.0, 70.0, depth) * rng.randf_range(0.8, 1.25),
			"drift": Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-5.0, 5.0)) * (0.4 + depth),
			"spin": rng.randf_range(-0.4, 0.4),
			"phase": rng.randf() * TAU,
			"hue": rng.randf(),
		})
	return out
