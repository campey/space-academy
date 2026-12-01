class_name LaunchBurnGame
extends BurnGame
## Two phases: aim and launch with the slingshot, then use prograde and retrograde
## burns (and time warp) to adjust the orbit onto the target. Letting go of a burn
## button grades the attempt, as in the burn game. "Re-aim" goes back to the launch
## before you have burned.

var _pull := Vector2.ZERO
var _dragging := false
var _launch_vel := Vector2.ZERO
var _btn_reaim: Button
var _launch_typed := false


func _ready() -> void:
	super._ready()
	_btn_reaim = _make_button(_bar, "Re-aim")
	_btn_reaim.pressed.connect(reaim)
	_bar.move_child(_btn_reaim, 0)
	_set_bar_visible(not _aiming)


func _on_setup() -> void:
	super._on_setup()
	_aiming = true
	_dragging = false
	_pull = Vector2.ZERO
	_launch_vel = Vector2.ZERO
	_set_bar_visible(false)


func is_aiming() -> bool:
	return _aiming


func pull_to_velocity(pull: Vector2) -> Vector2:
	return LevelSim.pull_to_velocity(pull, SlingshotGame.MAX_PULL_PX, float(level.max_speed))


## Launch with a velocity in m/s (screen frame: prograde right, radial up). The
## attempt is not graded until the burn.
func launch(vel: Vector2) -> void:
	_pos = LevelSim.start_pos(level)
	_vel = vel
	_launch_vel = vel
	_launch_typed = false
	_typed_burn = false
	_auto_burn = 0.0
	_time = 0.0
	_acc = 0.0
	_warp_idx = 0
	_burn_time = 0.0
	_burned = false
	_aiming = false
	_dragging = false
	_pull = Vector2.ZERO
	_set_bar_visible(true)
	_set_controls_enabled(true)
	if _btn_warp != null:
		_btn_warp.text = "Warp x1"


## Launch with typed numbers (see SlingshotGame.launch_typed).
func launch_typed(speed: float, angle_deg: float) -> String:
	if not _aiming or _locked:
		return "Re-aim first to launch again."
	if speed <= 0.0:
		return "The speed needs to be more than 0."
	if speed > float(level.max_speed) + 0.5:
		return "Too fast: this slingshot's max is %s m/s." % MissionMaths._n(level.max_speed)
	var a := deg_to_rad(angle_deg)
	launch(LevelSim.velocity_from(speed * cos(a), speed * sin(a)))
	_launch_typed = true
	return ""


## Calculated if the launch was typed and any burn was typed too.
func attempt_was_calculated() -> bool:
	return _launch_typed and (_burn_time <= 0.0 or _typed_burn)


## The launch velocity of the current pull while aiming, else zero.
func current_aim() -> Vector2:
	return pull_to_velocity(_pull) if _aiming and _dragging else Vector2.ZERO


## Go back to aiming the launch (only before the attempt has been graded).
func reaim() -> void:
	if _locked:
		return
	_aiming = true
	_dragging = false
	_pull = Vector2.ZERO
	_set_bar_visible(false)


func apply_reference() -> void:
	var ref: Dictionary = level.reference
	var vel := LevelSim.velocity_from(ref.prograde, ref.radial)
	launch(vel)
	var end := LevelSim.simulate_burn_from(level, _pos, vel, ref.plan)
	_pos = end.pos
	_vel = end.vel
	var first: Dictionary = ref.plan[0]
	_burn_dir = 1 if first.dir == "prograde" else -1
	_burn_time = float(first.duration)
	check_orbit()


func _attempt_prefix() -> String:
	return "%d°  %s, " % [roundi(LevelSim.launch_angle_deg(_launch_vel)), Units.kmh_text(_launch_vel.length())]


func _set_bar_visible(on: bool) -> void:
	if _bar != null:
		_bar.visible = on


func _view() -> WorldView:
	return WorldView.from_frame(_frame, size - Vector2(0, 200))


func _gui_input(event: InputEvent) -> void:
	if not _aiming or _locked:
		return
	var origin := _view().to_screen(LevelSim.start_pos(level))
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_pull = (event.position - origin).limit_length(SlingshotGame.MAX_PULL_PX)
		elif _dragging:
			_dragging = false
			if _pull.length() >= SlingshotGame.MIN_PULL_PX:
				launch(pull_to_velocity(_pull))
			else:
				_pull = Vector2.ZERO
	elif event is InputEventMouseMotion and _dragging:
		_pull = (event.position - origin).limit_length(SlingshotGame.MAX_PULL_PX)


func _draw_aim() -> void:
	var view := _view()
	var radius: float = level.planet.radius
	SceneDraw.background(self, size, _stars)
	SceneDraw.planet(self, view, level)
	SceneDraw.goal_and_story(self, view, level)
	var origin := view.to_screen(LevelSim.start_pos(level))
	for e in visible_trails():
		SceneDraw.path(self, view, e.path, Color(Palette.GOOD if e.passed else Palette.BAD, 0.3), 2.0)
	var ms := 42.0
	var alt_px := (LevelSim.start_pos(level).length() - radius) * view.scale
	var lift := Vector2(0.0, -maxf(0.0, ms * 1.5 - alt_px))
	if _dragging:
		var vel := pull_to_velocity(_pull)
		var pos := LevelSim.start_pos(level)
		var pts := OrbitMath.preview_points(level.planet.mu, radius, pos, vel)
		if level.preview == "full":
			SceneDraw.path(self, view, pts, Palette.PREVIEW, 3.0)
			if level.markers:
				SceneDraw.apsis_markers(self, view, level, pos, vel, level.phase != "play")
		elif level.preview == "fading":
			SceneDraw.path(self, view, pts, Palette.PREVIEW, 3.0, 0.3, true)
		var at := origin + lift + _pull
		draw_line(origin + lift + Vector2(-26, 8), at, Palette.ACCENT, 5.0, true)
		draw_line(origin + lift + Vector2(26, 8), at, Palette.ACCENT, 5.0, true)
		Mascot.draw_at(self, at, ms, skin, _anim, _anim_t)
		SceneDraw.angle_gauge(self, origin, vel)
		SceneDraw.text(self, Vector2(24, 48), "Angle %d°    Speed %s" % [roundi(LevelSim.launch_angle_deg(vel)), Units.speed_text(vel.length())], 32)
	else:
		Mascot.draw_at(self, origin + lift, ms, skin, _anim, _anim_t)
		SceneDraw.text(self, Vector2(24, 48), "Pull back to launch. Then burn to adjust.", 30, Palette.MUTED)
	SceneDraw.history_panel(self, history, 140.0)
