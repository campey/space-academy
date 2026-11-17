class_name MeerkitAnims
extends RefCounted
## The meerkit's animations, cut from the sprite sheet in art/meerkit/.
## Each animation is a list of frame numbers in one row of the sheet, played at
## `fps`. Looping animations repeat; the others hold their last frame.

const ANIMS := {
	"idle": {"row": "idle", "frames": [0, 1, 2, 3], "fps": 3.0, "loop": true},
	"wave": {"row": "idle", "frames": [4, 5, 6, 7, 6, 5], "fps": 7.0, "loop": true},
	"move": {"row": "move", "frames": [1, 2, 3, 4, 5, 6, 7, 8], "fps": 10.0, "loop": true},
	"action": {"row": "action", "frames": [0, 1, 2, 3, 4, 5, 6, 7], "fps": 5.0, "loop": true},
	"jump": {"row": "jump", "frames": [0, 1, 2, 3, 4, 5, 6, 7], "fps": 9.0, "loop": true},
	"hit": {"row": "hit", "frames": [0, 1, 2, 3, 4, 5, 6], "fps": 7.0, "loop": false},
}


## The frame file name (without extension) for an animation `t` seconds after it
## started, e.g. "jump_3". Unknown animations fall back to idle.
static func frame_name(anim: String, t: float) -> String:
	var a: Dictionary = ANIMS.get(anim, ANIMS.idle)
	var frames: Array = a.frames
	var step := int(maxf(t, 0.0) * float(a.fps))
	var i := step % frames.size() if a.loop else mini(step, frames.size() - 1)
	return "%s_%d" % [a.row, frames[i]]


## Every frame name any animation can show.
static func all_frame_names() -> Array:
	var seen := {}
	for anim in ANIMS:
		var a: Dictionary = ANIMS[anim]
		for f in a.frames:
			seen["%s_%d" % [a.row, f]] = true
	return seen.keys()
