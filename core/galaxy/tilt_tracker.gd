class_name TiltTracker
extends RefCounted
## Turns the phone's gravity vector into a smooth, bounded tilt offset.
##
## It measures tilt *relative to how the phone is being held*: the resting pose
## slowly follows the current pose, so the offset is non-zero while you tilt and
## settles back to zero when you hold still. That makes it independent of the
## sensor's axis conventions and of how you happen to hold the phone.

## Seconds-ish for the resting pose to catch up with the current pose.
const RELAX_RATE := 0.35
## Gravity change (m/s^2) that counts as a full tilt.
const FULL_TILT := 4.0
const FOLLOW_RATE := 8.0

var offset := Vector2.ZERO
var _rest := Vector3.ZERO
var _has_rest := false


## Feed one gravity reading; returns the offset in -1..1 on each axis (x right,
## y down), length at most 1. A zero vector (no sensor) eases the offset to zero.
func update(gravity: Vector3, delta: float) -> Vector2:
	var target := Vector2.ZERO
	if gravity.length() >= 0.5:
		if not _has_rest:
			_rest = gravity
			_has_rest = true
		_rest = _rest.lerp(gravity, clampf(RELAX_RATE * delta, 0.0, 1.0))
		var d := gravity - _rest
		target = Vector2(d.x, -d.y) / FULL_TILT
		target = target.limit_length(1.0)
	offset = offset.lerp(target, clampf(FOLLOW_RATE * delta, 0.0, 1.0))
	return offset
