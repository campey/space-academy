class_name MarkerArt
extends RefCounted
## The story props a mission asks you to reach: a supply crate, the base, a weather
## balloon, an antenna, a flag, a selfie spot, a satellite or the station. Drawn at
## the goal so the target has a reason to exist.

const LABELS := {
	"crate": "Supply crate",
	"base": "Base",
	"balloon": "Weather balloon",
	"antenna": "Relay antenna",
	"flag": "Flag",
	"camera": "Selfie spot",
	"station": "Burrow-1",
	"satellite": "Satellite",
}
## Where props that are not on the ground sit, in degrees clockwise from straight up.
## Every mission starts at the top, so the far side keeps props clear of the meerkit.
const RING_ANGLE_DEG := 135.0


static func is_known(kind: String) -> bool:
	return LABELS.has(kind)


## Where the level's marker sits in world metres (planet at the origin): on the
## surface for a landing zone, on the ring for an altitude goal, otherwise beside
## the planet.
static func marker_world_pos(level: Dictionary) -> Vector2:
	var radius: float = level.planet.radius
	for g in level.goals:
		match g.type:
			"land_in_zone":
				return _on_circle(radius, g.center_deg)
			"apoapsis_alt_between":
				return _on_circle(radius + (g.min + g.max) * 0.5, RING_ANGLE_DEG)
			"apoapsis_alt_at_least", "periapsis_alt_at_least":
				return _on_circle(radius + g.value, RING_ANGLE_DEG)
			"periapsis_alt_between":
				return _on_circle(radius + (g.min + g.max) * 0.5, RING_ANGLE_DEG)
	return _on_circle(radius * 1.55, RING_ANGLE_DEG)


static func _on_circle(r: float, deg_clockwise_from_up: float) -> Vector2:
	var a := deg_to_rad(deg_clockwise_from_up)
	return Vector2(sin(a), -cos(a)) * r


## Draw the level's marker, if it has one. Call from inside _draw.
static func draw(ci: CanvasItem, view: WorldView, level: Dictionary) -> void:
	var story: Dictionary = level.get("story", {})
	var kind: String = story.get("marker", "")
	if kind == "":
		return
	var on_surface := false
	for g in level.goals:
		if g.type == "land_in_zone":
			on_surface = true
	var t := Time.get_ticks_msec() / 1000.0
	var at := view.to_screen(marker_world_pos(level))
	var s := 30.0
	if on_surface:
		at += Vector2(0.0, -s * 0.9)
	else:
		at += Vector2(0.0, sin(t * 2.0) * 3.0)
	draw_icon(ci, kind, at, s, t)
	ci.draw_string(ThemeDB.fallback_font, at + Vector2(-110.0, s + 26.0), LABELS[kind],
		HORIZONTAL_ALIGNMENT_CENTER, 220, 22, Color(Palette.GOOD, 0.95))


static func draw_icon(ci: CanvasItem, kind: String, c: Vector2, s: float, t: float) -> void:
	match kind:
		"crate":
			ci.draw_rect(Rect2(c - Vector2(s, s * 0.8), Vector2(s * 2.0, s * 1.6)), Color("b07d3c"))
			ci.draw_rect(Rect2(c - Vector2(s, s * 0.8), Vector2(s * 2.0, s * 1.6)), Color("6b4a1f"), false, 3.0)
			ci.draw_line(c + Vector2(-s, -s * 0.8), c + Vector2(s, s * 0.8), Color("6b4a1f"), 3.0)
			ci.draw_line(c + Vector2(s, -s * 0.8), c + Vector2(-s, s * 0.8), Color("6b4a1f"), 3.0)
		"base":
			var dome := PackedVector2Array()
			for i in 21:
				var a := PI + PI * float(i) / 20.0
				dome.append(c + Vector2(cos(a) * s * 1.3, sin(a) * s * 1.1 + s * 0.5))
			ci.draw_colored_polygon(dome, Color("cfd6e8"))
			ci.draw_rect(Rect2(c + Vector2(-s * 1.4, s * 0.5), Vector2(s * 2.8, s * 0.3)), Color("8a93ad"))
			ci.draw_rect(Rect2(c + Vector2(-s * 0.25, s * 0.0), Vector2(s * 0.5, s * 0.5)), Color("3b6ea5"))
			ci.draw_line(c + Vector2(0, -s * 0.6), c + Vector2(0, -s * 1.3), Color("cfd6e8"), 3.0)
			ci.draw_circle(c + Vector2(0, -s * 1.3), 4.0, Color("ff8a8a") if int(t * 2.0) % 2 == 0 else Color("7a3a3a"))
		"balloon":
			ci.draw_line(c + Vector2(-s * 0.4, s * 0.7), c + Vector2(-s * 0.2, s * 1.3), Color("cfd6e8"), 2.0)
			ci.draw_line(c + Vector2(s * 0.4, s * 0.7), c + Vector2(s * 0.2, s * 1.3), Color("cfd6e8"), 2.0)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.3, s * 1.3), Vector2(s * 0.6, s * 0.4)), Color("8a6a3a"))
			ci.draw_circle(c, s * 0.95, Color("ff6b6b"))
			ci.draw_arc(c, s * 0.95, 0.0, TAU, 28, Color("fff2f2"), 4.0, true)
			ci.draw_line(c + Vector2(0, -s * 0.95), c + Vector2(0, s * 0.8), Color(1, 1, 1, 0.55), 5.0)
		"antenna":
			ci.draw_line(c + Vector2(0, s * 1.0), c + Vector2(0, -s * 0.5), Color("cfd6e8"), 4.0)
			ci.draw_arc(c + Vector2(0, -s * 0.5), s * 0.9, PI * 1.1, PI * 1.9, 16, Color("cfd6e8"), 4.0, true)
			ci.draw_line(c + Vector2(0, -s * 0.5), c + Vector2(s * 0.6, -s * 1.1), Color("cfd6e8"), 3.0)
			ci.draw_circle(c + Vector2(s * 0.6, -s * 1.1), 4.0, Color("ff8a8a") if int(t * 2.0) % 2 == 0 else Color("7a3a3a"))
		"flag":
			ci.draw_line(c + Vector2(-s * 0.4, s * 1.1), c + Vector2(-s * 0.4, -s * 1.1), Color("cfd6e8"), 4.0)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.4, -s * 1.1), c + Vector2(s * 1.0, -s * 0.6 + sin(t * 4.0) * 3.0), c + Vector2(-s * 0.4, -s * 0.1)]), Color("ff6b6b"))
		"camera":
			ci.draw_rect(Rect2(c - Vector2(s * 1.1, s * 0.7), Vector2(s * 2.2, s * 1.4)), Color("2b3358"))
			ci.draw_rect(Rect2(c - Vector2(s * 1.1, s * 0.7), Vector2(s * 2.2, s * 1.4)), Color("9aa3c7"), false, 3.0)
			ci.draw_circle(c, s * 0.5, Color("0b1026"))
			ci.draw_arc(c, s * 0.5, 0.0, TAU, 20, Color("8cc0f0"), 3.0, true)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.9, -s * 0.95), Vector2(s * 0.5, s * 0.25)), Color("9aa3c7"))
			if int(t * 2.0) % 2 == 0:
				for k in 4:
					var a := PI * 0.25 + PI * 0.5 * float(k)
					ci.draw_line(c + Vector2(s * 0.8, -s * 1.0) + Vector2.from_angle(a) * s * 0.15, c + Vector2(s * 0.8, -s * 1.0) + Vector2.from_angle(a) * s * 0.55, Color("fff2b0"), 3.0)
		"station":
			GalaxyArt.draw_object(ci, "station", c, s * 1.2, 0.0, 0.0, Vector2.ZERO)
		"satellite":
			GalaxyArt.draw_object(ci, "satellite", c, s * 1.2, 0.0, 0.0, Vector2.ZERO)
