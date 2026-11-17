class_name Parallax
extends RefCounted
## Layer offsets for the galaxy background. Depth runs from 0 (infinitely far,
## never moves) to 1 (nearest). Nearer layers move more, which sells the depth.

## Pixels a depth-1 layer shifts at full tilt.
const TILT_PIXELS := 70.0
## How much of the scroll a depth-1 layer follows (0 = pinned, 1 = scrolls with the content).
const SCROLL_FACTOR := 0.18


static func layer_offset(tilt: Vector2, scroll: float, depth: float) -> Vector2:
	return -tilt * TILT_PIXELS * depth + Vector2(0.0, -scroll * SCROLL_FACTOR * depth)


## Wrap a point into [0, area) on both axes so layers loop forever.
static func wrap(p: Vector2, area: Vector2) -> Vector2:
	return Vector2(fposmod(p.x, area.x), fposmod(p.y, area.y))
