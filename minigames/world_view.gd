class_name WorldView
extends RefCounted
## Maps world metres (planet at the origin) to screen pixels.

var center := Vector2.ZERO
var scale := 1.0


static func fit(area: Vector2, view_radius: float) -> WorldView:
	var v := WorldView.new()
	v.center = area * 0.5
	v.scale = minf(area.x, area.y) * 0.5 * 0.92 / view_radius
	return v


func to_screen(p: Vector2) -> Vector2:
	return center + p * scale
