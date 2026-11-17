class_name GalaxyArt
extends RefCounted
## Little floating space objects, drawn from simple shapes. Call from inside a
## CanvasItem's _draw. `s` is the object's radius in pixels, `rot` its rotation.


static func draw_object(ci: CanvasItem, kind: String, c: Vector2, s: float, rot: float, hue: float, drift: Vector2) -> void:
	ci.draw_set_transform(c, rot, Vector2.ONE)
	match kind:
		"planet":
			_planet(ci, s, hue, false)
		"ringed":
			_planet(ci, s, hue, true)
		"moon":
			_moon(ci, s)
		"asteroid":
			_asteroid(ci, s, hue)
		"comet":
			ci.draw_set_transform(c, 0.0, Vector2.ONE)
			_comet(ci, s, drift)
		"satellite":
			_satellite(ci, s)
		"station":
			_station(ci, s)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _planet(ci: CanvasItem, s: float, hue: float, ring: bool) -> void:
	var base := Color.from_hsv(hue, 0.5, 0.82)
	var dark := Color.from_hsv(hue, 0.6, 0.45)
	if ring:
		_ring(ci, s, Color.from_hsv(fposmod(hue + 0.1, 1.0), 0.3, 0.9, 0.5), true)
	ci.draw_circle(Vector2.ZERO, s, base)
	ci.draw_circle(Vector2(s * 0.28, s * 0.22), s * 0.78, dark)
	ci.draw_circle(Vector2(-s * 0.12, -s * 0.1), s * 0.74, base)
	for i in 3:
		var y := -s * 0.35 + s * 0.35 * i
		var half := sqrt(maxf(s * s - y * y, 0.0)) * 0.92
		ci.draw_line(Vector2(-half, y), Vector2(half, y), Color(1, 1, 1, 0.12), maxf(s * 0.08, 1.0))
	if ring:
		_ring(ci, s, Color.from_hsv(fposmod(hue + 0.1, 1.0), 0.3, 0.9, 0.8), false)


static func _ring(ci: CanvasItem, s: float, color: Color, back_half: bool) -> void:
	# The ring is an ellipse; draw the far half before the planet and the near half after.
	var pts := PackedVector2Array()
	var a0 := PI if back_half else 0.0
	for i in 25:
		var a := a0 + PI * float(i) / 24.0
		pts.append(Vector2(cos(a) * s * 1.75, sin(a) * s * 0.5))
	ci.draw_polyline(pts, color, maxf(s * 0.12, 1.5), true)


static func _moon(ci: CanvasItem, s: float) -> void:
	ci.draw_circle(Vector2.ZERO, s, Color("b9bcc8"))
	ci.draw_circle(Vector2(s * 0.25, s * 0.2), s * 0.8, Color("9a9eae"))
	ci.draw_circle(Vector2(-s * 0.1, -s * 0.1), s * 0.8, Color("c7cad6"))
	for c in [Vector2(-0.3, -0.25), Vector2(0.25, 0.1), Vector2(-0.1, 0.4)]:
		ci.draw_circle(c * s, s * 0.17, Color("8c90a2"))


static func _asteroid(ci: CanvasItem, s: float, hue: float) -> void:
	var pts := PackedVector2Array()
	var n := 8
	for i in n:
		var a := TAU * float(i) / float(n)
		var wobble := 0.72 + 0.28 * absf(sin(hue * 40.0 + float(i) * 2.3))
		pts.append(Vector2(cos(a), sin(a)) * s * wobble)
	ci.draw_colored_polygon(pts, Color("7d6f64"))
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("a89888"), maxf(s * 0.07, 1.0), true)
	ci.draw_circle(Vector2(-s * 0.2, -s * 0.1), s * 0.16, Color("5f554d"))
	ci.draw_circle(Vector2(s * 0.25, s * 0.2), s * 0.11, Color("5f554d"))


static func _comet(ci: CanvasItem, s: float, drift: Vector2) -> void:
	var back := (-drift).normalized() if drift.length() > 0.01 else Vector2.LEFT
	var side := back.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([side * s * 0.5, -side * s * 0.5, back * s * 4.5]), Color(0.7, 0.9, 1.0, 0.28))
	ci.draw_colored_polygon(PackedVector2Array([side * s * 0.3, -side * s * 0.3, back * s * 2.6]), Color(0.85, 0.97, 1.0, 0.5))
	ci.draw_circle(Vector2.ZERO, s * 0.55, Color("eaf6ff"))


static func _satellite(ci: CanvasItem, s: float) -> void:
	ci.draw_rect(Rect2(-s * 0.3, -s * 0.3, s * 0.6, s * 0.6), Color("c9ced9"))
	for side in [-1.0, 1.0]:
		ci.draw_rect(Rect2(side * s * 0.4 - s * 0.35 + (s * 0.35 if side > 0 else 0.0), -s * 0.22, s * 0.7, s * 0.44), Color("3b6ea5"))
		ci.draw_line(Vector2(side * s * 0.3, 0), Vector2(side * s * 0.5, 0), Color("c9ced9"), maxf(s * 0.06, 1.0))
	ci.draw_line(Vector2(0, -s * 0.3), Vector2(0, -s * 0.7), Color("c9ced9"), maxf(s * 0.05, 1.0))
	ci.draw_circle(Vector2(0, -s * 0.72), s * 0.08, Color("ffb347"))


static func _station(ci: CanvasItem, s: float) -> void:
	ci.draw_arc(Vector2.ZERO, s * 0.8, 0.0, TAU, 28, Color("c9ced9"), maxf(s * 0.12, 1.5), true)
	ci.draw_line(Vector2(-s * 0.8, 0), Vector2(s * 0.8, 0), Color("9aa3c7"), maxf(s * 0.08, 1.0))
	ci.draw_line(Vector2(0, -s * 0.8), Vector2(0, s * 0.8), Color("9aa3c7"), maxf(s * 0.08, 1.0))
	ci.draw_circle(Vector2.ZERO, s * 0.22, Color("e6e9f5"))
	ci.draw_circle(Vector2(s * 0.8, 0), s * 0.1, Color("ffb347"))
