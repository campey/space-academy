class_name PathLayout
extends RefCounted
## Where the lesson stones sit on the winding path.

const MARGIN := 190.0


## Centres of `count` stones, `step` px apart vertically starting at `top`,
## swinging left and right across `width`.
static func positions(count: int, width: float, top: float, step: float) -> Array:
	var out: Array = []
	var swing := width * 0.5 - MARGIN - 20.0
	for i in count:
		var x := width * 0.5 + sin(float(i) * 1.15) * swing
		out.append(Vector2(clampf(x, MARGIN, width - MARGIN), top + float(i) * step))
	return out


## Height the scrolling content needs to show every stone plus `bottom` of room.
static func content_height(points: Array, bottom: float) -> float:
	if points.is_empty():
		return bottom
	return points[points.size() - 1].y + bottom
