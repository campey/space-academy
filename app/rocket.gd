class_name Rocket
extends RefCounted
## The meerkit's little rocket: a white body, orange nose and fins, and a round
## window with the meerkit's face in it. Drawn from shapes inside a CanvasItem's
## _draw. The face stays upright whichever way the rocket points.

const LENGTH := 165.0  # pixels, nose tip to nozzle
const BODY := Color("eef2f7")
const TRIM := Color("ff8a3d")
const STRIPE := Color("2b3a67")
const METAL := Color("8a9bb0")
const OUTLINE := Color("141b33")
const GLASS := Color("78aad7")
const BASE := -0.44  # nozzle end, in lengths from the centre (the nose tip is +0.52)
const WINDOW := 0.07  # window centre, in lengths along the nose direction
const WINDOW_R := 0.12
const BOARD_SECONDS := 1.6  # the meerkit climbing aboard at the start of a level

static var _face: Texture2D


## Where the rocket's centre sits when it stands on `ground` with its nozzle down.
static func standing_centre(ground: Vector2, up: Vector2, length: float = LENGTH) -> Vector2:
	return ground - up * BASE * length


## Where the window is for a rocket centred on `c` pointing along `heading`.
static func window_at(c: Vector2, heading: Vector2, length: float = LENGTH) -> Vector2:
	return c + heading.normalized() * WINDOW * length


## Draw the rocket centred on `c`, its nose along `heading`. `flame` (0 to 1) is
## the engine's thrust; `aboard` puts the meerkit's face in the window.
static func draw(ci: CanvasItem, c: Vector2, heading: Vector2, skin: String, flame: float = 0.0,
		aboard: bool = true, t: float = 0.0, length: float = LENGTH) -> void:
	var u := heading.normalized() if heading.length() > 1e-6 else Vector2.UP
	var n := u.orthogonal()
	var pt := func(a: float, b: float) -> Vector2: return c + u * (a * length) + n * (b * length)
	if flame > 0.0:
		var flick := 1.0 + 0.18 * sin(t * 47.0) + 0.08 * sin(t * 83.0)
		var tip: float = BASE - 0.42 * flame * flick
		ci.draw_colored_polygon(PackedVector2Array([pt.call(BASE, 0.1), pt.call(BASE, -0.1), pt.call(tip, 0.0)]), TRIM)
		var inner: float = BASE - 0.24 * flame * flick
		ci.draw_colored_polygon(PackedVector2Array([pt.call(BASE, 0.055), pt.call(BASE, -0.055), pt.call(inner, 0.0)]), Color("ffe27a"))
	# Fins, behind the body.
	for side in [1.0, -1.0]:
		var fin := PackedVector2Array([pt.call(-0.08, 0.14 * side), pt.call(-0.34, 0.14 * side),
			pt.call(-0.46, 0.29 * side), pt.call(-0.3, 0.29 * side)])
		ci.draw_colored_polygon(fin, TRIM)
		ci.draw_polyline(_closed(fin), OUTLINE, 2.5, true)
	# Nozzle.
	var nozzle := PackedVector2Array([pt.call(-0.34, 0.08), pt.call(-0.34, -0.08), pt.call(BASE, -0.11), pt.call(BASE, 0.11)])
	ci.draw_colored_polygon(nozzle, METAL)
	ci.draw_polyline(_closed(nozzle), OUTLINE, 2.5, true)
	# Body with an ogive nose: one outline, the nose painted over in orange.
	var body := PackedVector2Array()
	var nose := PackedVector2Array()
	body.append(pt.call(-0.36, -0.15))
	body.append(pt.call(-0.36, 0.15))
	for k in 13:
		var f := float(k) / 12.0
		var p: Vector2 = pt.call(0.2 + 0.32 * f, 0.15 * cos(f * PI * 0.5))
		body.append(p)
		if f >= 0.25:
			nose.append(p)
	for k in range(11, -1, -1):
		var f := float(k) / 12.0
		var p: Vector2 = pt.call(0.2 + 0.32 * f, -0.15 * cos(f * PI * 0.5))
		body.append(p)
		if f >= 0.25:
			nose.append(p)
	ci.draw_colored_polygon(body, BODY)
	ci.draw_colored_polygon(nose, TRIM)
	var band := PackedVector2Array([pt.call(-0.27, 0.15), pt.call(-0.2, 0.15), pt.call(-0.2, -0.15), pt.call(-0.27, -0.15)])
	ci.draw_colored_polygon(band, STRIPE)
	ci.draw_polyline(_closed(body), OUTLINE, 3.0, true)
	# Window.
	var w: Vector2 = pt.call(WINDOW, 0.0)
	var r := WINDOW_R * length
	ci.draw_circle(w, r + 3.5, METAL)
	ci.draw_circle(w, r, GLASS)
	if aboard:
		if Mascot.uses_sprites(skin):
			ci.draw_texture_rect(face(), Rect2(w - Vector2(r, r), Vector2(r, r) * 2.0), false)
		else:
			Mascot._kitten(ci, w + Vector2(0, -r * 0.05), r * 0.8)
	ci.draw_arc(w, r - 2.0, deg_to_rad(200.0), deg_to_rad(250.0), 8, Color(1, 1, 1, 0.55), 2.5, true)
	ci.draw_arc(w, r + 3.5, 0.0, TAU, 36, OUTLINE, 2.5, true)


## The rocket waiting on the pad while the meerkit hops in through the window.
## `t` runs from 0 to BOARD_SECONDS. Returns true once the meerkit is aboard.
static func draw_boarding(ci: CanvasItem, ground: Vector2, up: Vector2, skin: String, t: float, sprite_size: float) -> bool:
	var c := standing_centre(ground, up)
	var k := clampf(t / BOARD_SECONDS, 0.0, 1.0)
	if k >= 1.0:
		draw(ci, c, up, skin)
		return true
	draw(ci, c, up, skin, 0.0, false)
	var side := -up.orthogonal()  # to the left of the rocket as you look at it
	var stand := ground + side * (LENGTH * 0.62) + up * (sprite_size * 1.45)
	var window := window_at(c, up)
	var hop := clampf((k - 0.35) / 0.65, 0.0, 1.0)
	var at := stand.lerp(window, hop) + up * (sin(hop * PI) * LENGTH * 0.55)
	var scale := lerpf(1.0, 0.22, hop * hop)
	Mascot.draw_at(ci, at, sprite_size * scale, skin, "idle" if hop <= 0.0 else "jump", t)
	return false


static func face() -> Texture2D:
	if _face == null:
		_face = load("res://art/rocket/head.png")
	return _face


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var out := p.duplicate()
	out.append(p[0])
	return out
