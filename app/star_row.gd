class_name StarRow
extends Control
## Three small stars, `value` of them filled.

var value := 0:
	set(v):
		value = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(150, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := minf(size.y * 0.45, size.x / 7.0)
	for i in 3:
		var c := Vector2(size.x * (0.2 + 0.3 * i), size.y * 0.5)
		var pts := PackedVector2Array()
		for k in 10:
			var rad := r if k % 2 == 0 else r * 0.45
			var ang := -PI / 2.0 + k * PI / 5.0
			pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(pts, Palette.STAR_ON if i < value else Palette.STAR_OFF)
