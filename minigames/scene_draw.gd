class_name SceneDraw
extends RefCounted
## Drawing helpers shared by the mini-games. Call from inside _draw.

static func make_stars(count: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	for i in count:
		out.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.8, 2.4)))
	return out


static func background(ci: CanvasItem, area: Vector2, stars: Array) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, area), Palette.SPACE)
	for s in stars:
		ci.draw_circle(Vector2(s.x * area.x, s.y * area.y), s.z, Color(1, 1, 1, 0.35 + 0.1 * s.z))


static func planet(ci: CanvasItem, view: WorldView, level: Dictionary) -> void:
	var r: float = level.planet.radius * view.scale
	# Enough points that the horizon stays smooth even in a close-up.
	var n := clampi(int(r / 3.0), 96, 4096)
	ci.draw_colored_polygon(_disc(view.center, r * 1.06, n), Color(Palette.PLANET_EDGE.r, Palette.PLANET_EDGE.g, Palette.PLANET_EDGE.b, 0.18))
	ci.draw_colored_polygon(_disc(view.center, r, n), Palette.PLANET)
	ci.draw_arc(view.center, r, 0.0, TAU, n, Palette.PLANET_EDGE, 3.0, true)


static func _disc(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(n)
	for i in n:
		var a := TAU * float(i) / float(n)
		pts[i] = c + Vector2(cos(a), sin(a)) * r
	return pts


static func dashed_circle(ci: CanvasItem, c: Vector2, radius: float, color: Color, width: float) -> void:
	var segments := 72
	for i in segments:
		if i % 2 == 0:
			var a0 := TAU * i / segments
			ci.draw_arc(c, radius, a0, a0 + TAU / segments, 4, color, width, true)


static func goal_markers(ci: CanvasItem, view: WorldView, level: Dictionary) -> void:
	var planet_r: float = level.planet.radius
	for g in level.goals:
		match g.type:
			"apoapsis_alt_at_least", "periapsis_alt_at_least":
				dashed_circle(ci, view.center, (planet_r + g.value) * view.scale, Color(Palette.GOOD, 0.8), 3.0)
			"apoapsis_alt_between", "periapsis_alt_between":
				var mid: float = planet_r + (g.min + g.max) * 0.5
				ci.draw_arc(view.center, mid * view.scale, 0.0, TAU, 128, Color(Palette.GOOD, 0.16), (g.max - g.min) * view.scale)
				dashed_circle(ci, view.center, (planet_r + g.min) * view.scale, Color(Palette.GOOD, 0.7), 2.0)
				dashed_circle(ci, view.center, (planet_r + g.max) * view.scale, Color(Palette.GOOD, 0.7), 2.0)
			"land_in_zone":
				# Zone angle is measured clockwise from the launch point (screen up).
				var a0: float = deg_to_rad(-90.0 + g.center_deg - g.half_width_deg)
				var a1: float = deg_to_rad(-90.0 + g.center_deg + g.half_width_deg)
				ci.draw_arc(view.center, planet_r * view.scale + 6.0, a0, a1, 24, Palette.GOOD, 14.0, true)


## The goal rings plus the story prop (crate, base, station...) the mission is about.
static func goal_and_story(ci: CanvasItem, view: WorldView, level: Dictionary) -> void:
	goal_markers(ci, view, level)
	MarkerArt.draw(ci, view, level)


static func path(ci: CanvasItem, view: WorldView, pts: PackedVector2Array, color: Color, width: float, upto: float = 1.0, fade: bool = false) -> void:
	var n := pts.size()
	var last := int(float(n - 1) * clampf(upto, 0.0, 1.0))
	for i in last:
		var col := color
		if fade:
			col.a = color.a * (1.0 - float(i) / float(maxi(last, 1)))
		ci.draw_line(view.to_screen(pts[i]), view.to_screen(pts[i + 1]), col, width, true)


static func apsis_markers(ci: CanvasItem, view: WorldView, level: Dictionary, pos: Vector2, vel: Vector2, labelled: bool) -> void:
	var el := OrbitMath.elements(level.planet.mu, pos, vel)
	if not el.bound or el.periapsis_dir == Vector2.ZERO:
		return
	var font := ThemeDB.fallback_font
	var pe: Vector2 = view.to_screen(el.periapsis_dir * el.periapsis)
	var ap: Vector2 = view.to_screen(-el.periapsis_dir * el.apoapsis)
	ci.draw_circle(ap, 8.0, Palette.ACCENT)
	if labelled:
		ci.draw_string(font, ap + Vector2(12, -12), "Ap", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.ACCENT)
	# A periapsis inside the planet is not a place the meerkat can reach.
	if el.periapsis >= level.planet.radius:
		ci.draw_circle(pe, 8.0, Palette.ACCENT)
		if labelled:
			ci.draw_string(font, pe + Vector2(12, -12), "Pe", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.ACCENT)


static func text(ci: CanvasItem, at: Vector2, s: String, size: int = 28, color: Color = Palette.TEXT) -> void:
	ci.draw_string(ThemeDB.fallback_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## The "This mission" panel: the last few attempts, newest first. An attempt in
## flight shows only what the player did; its outcome appears when it completes.
static func history_panel(ci: CanvasItem, log: AttemptLog, header_y: float) -> void:
	var rows := log.recent(5)
	if rows.is_empty():
		return
	var line_h := 36.0
	var y := header_y + 40.0
	text(ci, Vector2(24, header_y), "This mission", 24, Palette.MUTED)
	for e in rows:
		var dot := Palette.MUTED
		var outcome := "In flight..."
		if e.resolved:
			dot = Palette.GOOD if e.passed else Palette.BAD
			outcome = e.summary
		ci.draw_circle(Vector2(34, y - 9), 8.0, dot)
		text(ci, Vector2(56, y), "#%d  %s   %s" % [e.number, e.label, outcome], 26, Palette.TEXT if e.passed else Palette.MUTED)
		y += line_h


## A dashed horizon through the launch point and an arc up to the launch direction.
static func angle_gauge(ci: CanvasItem, origin: Vector2, vel: Vector2) -> void:
	var reach := 150.0
	for i in 8:
		var x0 := -reach + i * (2.0 * reach / 8.0)
		if i % 2 == 0:
			ci.draw_line(origin + Vector2(x0, 0), origin + Vector2(x0 + reach / 4.0, 0), Color(1, 1, 1, 0.5), 2.0)
	var ang := LevelSim.launch_angle_deg(vel)
	var screen_ang := -deg_to_rad(ang)
	ci.draw_arc(origin, 90.0, minf(0.0, screen_ang), maxf(0.0, screen_ang), 24, Palette.ACCENT, 4.0, true)
	var mid := Vector2.from_angle(screen_ang * 0.5) * 118.0
	text(ci, origin + mid + Vector2(-6, 8), "%d°" % roundi(ang), 26, Palette.ACCENT)
