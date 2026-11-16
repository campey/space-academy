class_name CardArt
extends Control
## The mascot, large, for cards and the lesson summary.

var skin := "meerkat"


func _draw() -> void:
	Mascot.draw_at(self, size * 0.5, minf(size.x, size.y) * 0.28, skin)
