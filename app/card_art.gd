class_name CardArt
extends Control
## The mascot, large, for cards and the lesson summary.

var skin := "meerkat"
var anim := "idle"
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	Mascot.draw_at(self, size * 0.5, clampf(minf(size.x, size.y) * 0.3, 40.0, 140.0), skin, anim, _t)
