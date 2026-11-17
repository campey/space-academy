class_name GalaxyBackground
extends Control
## A deep-space backdrop: three layers of twinkling stars plus drifting planets,
## asteroids, a comet and a satellite. Tilting the phone shifts the layers by
## depth (parallax) behind whatever is drawn on top; scrolling shifts them a
## little too. Without a motion sensor it still drifts and twinkles.

## Set by the screen that scrolls over this background (pixels scrolled).
var scroll := 0.0
## The current tilt offset, -1..1 per axis (also read by tests).
var tilt_offset := Vector2.ZERO

var _layers: Array = StarField.layers(11)
var _objects: Array = StarField.objects(11)
var _tilt := TiltTracker.new()
var _time := 0.0
var _use_mouse := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	# On a computer with no motion sensor, let the mouse stand in for tilt.
	_use_mouse = not OS.has_feature("mobile")


func _process(delta: float) -> void:
	_time += delta
	var g := Input.get_gravity()
	if g.length() < 0.5 and _use_mouse and size.x > 0.0:
		var m := get_local_mouse_position()
		g = Vector3((m.x / size.x - 0.5) * 10.0, -9.8 + (m.y / size.y - 0.5) * 10.0, 0.0)
	tilt_offset = _tilt.update(g, delta)
	queue_redraw()


func _draw() -> void:
	if size.x <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Palette.SPACE)
	_nebula()
	for layer in _layers:
		var off := Parallax.layer_offset(tilt_offset, scroll, layer.depth)
		for s in layer.stars:
			var p := Parallax.wrap(Vector2(s.x * size.x, s.y * size.y) + off, size)
			var twinkle := 0.55 + 0.35 * sin(_time * 1.6 + s.x * 40.0 + s.y * 17.0)
			var tint := Color(1.0, 0.92, 0.8) if int(s.x * 1000.0) % 5 == 0 else Color(0.85, 0.92, 1.0)
			draw_circle(p, s.z, Color(tint, twinkle))
	var margin := 160.0
	var area := size + Vector2(margin, margin) * 2.0
	for o in _objects:
		var off := Parallax.layer_offset(tilt_offset, scroll, o.depth)
		var bob := Vector2(0.0, sin(_time * 0.6 + o.phase) * 6.0 * o.depth)
		var raw: Vector2 = Vector2(o.pos.x * size.x, o.pos.y * size.y) + o.drift * _time + off + bob
		var p := Parallax.wrap(raw + Vector2(margin, margin), area) - Vector2(margin, margin)
		GalaxyArt.draw_object(self, o.kind, p, o.size, o.spin * _time + o.phase, o.hue, o.drift)


func _nebula() -> void:
	var off := Parallax.layer_offset(tilt_offset, scroll, 0.08)
	var blobs := [
		[Vector2(0.2, 0.25), Color(0.40, 0.20, 0.65), 330.0],
		[Vector2(0.85, 0.6), Color(0.15, 0.45, 0.60), 380.0],
		[Vector2(0.35, 0.9), Color(0.55, 0.20, 0.45), 300.0],
	]
	for b in blobs:
		var c: Vector2 = Vector2(b[0].x * size.x, b[0].y * size.y) + off
		for i in 7:
			var r: float = b[2] * (1.0 - float(i) / 8.0)
			draw_circle(c, r, Color(b[1], 0.028))
