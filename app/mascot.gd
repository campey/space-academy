class_name Mascot
extends RefCounted
## The meerkit (and the unlockable space kitten), drawn from simple shapes.
## Call draw_at from inside a CanvasItem's _draw.

const FUR := Color("c9a06b")
const FUR_LIGHT := Color("e6c99a")
const DARK := Color("3a2a1c")
const HELMET := Color(0.72, 0.9, 1.0)


## The meerkit uses the animated sprites; other skins keep their drawn art.
static func uses_sprites(skin: String) -> bool:
	return skin != "kitten"


static var _cache := {}


## A frame texture from art/meerkit/, loaded once.
static func texture(frame: String) -> Texture2D:
	if not _cache.has(frame):
		_cache[frame] = load("res://art/meerkit/%s.png" % frame)
	return _cache[frame]


## Draw the mascot centred on `c`. `s` is its size (the figure is about 3x tall);
## `anim` and `t` (seconds since the animation started) pick the sprite frame.
static func draw_at(ci: CanvasItem, c: Vector2, s: float, skin: String, anim: String = "idle", t: float = 0.0) -> void:
	if uses_sprites(skin):
		var h := s * 3.0
		var size := Vector2(h * 300.0 / 284.0, h)
		ci.draw_texture_rect(texture(MeerkitAnims.frame_name(anim, t)), Rect2(c - size * 0.5, size), false)
		return
	_kitten(ci, c, s)
	ci.draw_circle(c, s * 0.78, Color(HELMET.r, HELMET.g, HELMET.b, 0.14))
	ci.draw_arc(c, s * 0.78, 0.0, TAU, 40, Color(HELMET.r, HELMET.g, HELMET.b, 0.9), maxf(s * 0.05, 1.5), true)


static func _meerkat(ci: CanvasItem, c: Vector2, s: float) -> void:
	ci.draw_circle(c + Vector2(0, s * 0.62), s * 0.5, FUR)
	ci.draw_circle(c + Vector2(0, s * 0.7), s * 0.3, FUR_LIGHT)
	ci.draw_circle(c + Vector2(-s * 0.38, -s * 0.28), s * 0.13, DARK)
	ci.draw_circle(c + Vector2(s * 0.38, -s * 0.28), s * 0.13, DARK)
	ci.draw_circle(c, s * 0.5, FUR_LIGHT)
	ci.draw_circle(c + Vector2(-s * 0.2, -s * 0.04), s * 0.17, DARK)
	ci.draw_circle(c + Vector2(s * 0.2, -s * 0.04), s * 0.17, DARK)
	ci.draw_circle(c + Vector2(-s * 0.2, -s * 0.05), s * 0.085, Color.WHITE)
	ci.draw_circle(c + Vector2(s * 0.2, -s * 0.05), s * 0.085, Color.WHITE)
	ci.draw_circle(c + Vector2(-s * 0.19, -s * 0.04), s * 0.04, DARK)
	ci.draw_circle(c + Vector2(s * 0.21, -s * 0.04), s * 0.04, DARK)
	ci.draw_circle(c + Vector2(0, s * 0.22), s * 0.08, DARK)


static func _kitten(ci: CanvasItem, c: Vector2, s: float) -> void:
	var grey := Color("9aa0b5")
	var pink := Color("f2a7b8")
	ci.draw_circle(c + Vector2(0, s * 0.62), s * 0.48, grey)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.5, -s * 0.1), c + Vector2(-s * 0.4, -s * 0.72), c + Vector2(-s * 0.05, -s * 0.38)]), grey)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.5, -s * 0.1), c + Vector2(s * 0.4, -s * 0.72), c + Vector2(s * 0.05, -s * 0.38)]), grey)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.4, -s * 0.2), c + Vector2(-s * 0.37, -s * 0.5), c + Vector2(-s * 0.18, -s * 0.34)]), pink)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.4, -s * 0.2), c + Vector2(s * 0.37, -s * 0.5), c + Vector2(s * 0.18, -s * 0.34)]), pink)
	ci.draw_circle(c, s * 0.5, grey)
	ci.draw_circle(c + Vector2(-s * 0.2, -s * 0.04), s * 0.09, Color.WHITE)
	ci.draw_circle(c + Vector2(s * 0.2, -s * 0.04), s * 0.09, Color.WHITE)
	ci.draw_circle(c + Vector2(-s * 0.2, -s * 0.04), s * 0.045, DARK)
	ci.draw_circle(c + Vector2(s * 0.2, -s * 0.04), s * 0.045, DARK)
	ci.draw_circle(c + Vector2(0, s * 0.14), s * 0.06, pink)
	for side in [-1.0, 1.0]:
		ci.draw_line(c + Vector2(side * s * 0.12, s * 0.18), c + Vector2(side * s * 0.52, s * 0.1), Color(1, 1, 1, 0.7), 1.5)
		ci.draw_line(c + Vector2(side * s * 0.12, s * 0.22), c + Vector2(side * s * 0.52, s * 0.28), Color(1, 1, 1, 0.7), 1.5)
