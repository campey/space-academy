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


## The camera for a level (see LevelSim.view_frame), fitted to `area`.
static func for_level(level: Dictionary, area: Vector2) -> WorldView:
	return from_frame(LevelSim.view_frame(level), area)


static func from_frame(frame: Dictionary, area: Vector2) -> WorldView:
	var v := WorldView.new()
	v.scale = minf(area.x, area.y) * 0.5 * 0.92 / float(frame.radius)
	v.center = area * 0.5 - Vector2(frame.center) * v.scale
	return v


func to_screen(p: Vector2) -> Vector2:
	return center + p * scale
