class_name BurnGame
extends MiniGame
## Hold PROGRADE or RETROGRADE to thrust along or against your motion; letting
## go checks the orbit. Time warp gets you to the apsis faster (it drops to 1x
## while you burn); its top speed is scaled so a lap takes about ten seconds.
## "Check orbit" grades the orbit you have right now.

var _pos := Vector2.ZERO
var _vel := Vector2.ZERO
var _time := 0.0
var _acc := 0.0
var _warp_idx := 0
var _warps: Array = [1.0]
var _thrust := 0
var _locked := false
var _orbiting := false
var _burned := false
var _aiming := false  # true while a subclass is still aiming a launch
var _bar: HBoxContainer
var _burn_dir := 0
var _burn_time := 0.0
var _auto_burn := 0.0  # seconds left of a typed burn
var _typed_burn := false
var _heading := Vector2.ZERO  # where the rocket points on screen, turned smoothly
var history := AttemptLog.new()
var _view_radius := 300000.0
var _frame: Dictionary = {}
var _stars: Array = []
var _btn_pro: Button
var _btn_retro: Button
var _btn_warp: Button
var _btn_check: Button


func _ready() -> void:
	clip_contents = true
	_stars = SceneDraw.make_stars(70, 11)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 16.0
	bar.offset_right = -16.0
	bar.offset_top = -190.0
	bar.offset_bottom = -16.0
	bar.add_theme_constant_override("separation", 12)
	add_child(bar)
	_bar = bar
	_btn_retro = _make_button(bar, "RETROGRADE")
	_btn_pro = _make_button(bar, "PROGRADE")
	_btn_warp = _make_button(bar, "Warp x1")
	_btn_check = _make_button(bar, "Check orbit")
	_btn_pro.button_down.connect(begin_thrust.bind(1))
	_btn_pro.button_up.connect(end_thrust)
	_btn_retro.button_down.connect(begin_thrust.bind(-1))
	_btn_retro.button_up.connect(end_thrust)
	_btn_warp.pressed.connect(_cycle_warp)
	_btn_check.pressed.connect(check_orbit)


func _make_button(parent: Control, label: String) -> Button:
	var b := Button.new()
	b.text = label
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 28)
	parent.add_child(b)
	return b


func _on_setup() -> void:
	_pos = LevelSim.start_pos(level)
	_vel = LevelSim.start_velocity(level)
	_time = 0.0
	_acc = 0.0
	_thrust = 0
	_warp_idx = 0
	_warps = LevelSim.warp_steps(level)
	_locked = false
	_orbiting = false
	_burned = false
	_burn_dir = 0
	_burn_time = 0.0
	_auto_burn = 0.0
	_typed_burn = false
	_heading = Vector2.ZERO
	_view_radius = LevelSim.view_radius(level)
	_frame = LevelSim.view_frame(level)
	_set_controls_enabled(true)
	if _btn_warp != null:
		_btn_warp.text = "Warp x1"
	queue_redraw()


func apply_reference() -> void:
	var end := LevelSim.simulate_burn(level, level.reference.plan)
	_pos = end.pos
	_vel = end.vel
	check_orbit()


## Start a burn: +1 prograde, -1 retrograde.
func begin_thrust(dir: int) -> void:
	if _locked or _aiming:
		return
	_typed_burn = false
	_auto_burn = 0.0
	_thrust = dir
	_burn_dir = dir
	_burn_time = 0.0
	_burned = false


## Letting go of a burn button ends the burn and grades the orbit. A touch that
## never produced any thrust is ignored.
func end_thrust() -> void:
	var was_burning := _thrust != 0
	_thrust = 0
	if was_burning and _burned and not _locked:
		check_orbit()


## Burn for exactly `seconds` (the flight computer), starting now, then check the
## orbit as if the button had been let go. Returns an error message, or "".
func burn_typed(seconds: float, dir: String) -> String:
	if _aiming:
		return "Launch first."
	if _locked:
		return "This attempt is done."
	if seconds <= 0.0:
		return "The burn time needs to be more than 0."
	begin_thrust(1 if dir == "prograde" else -1)
	_auto_burn = seconds
	_typed_burn = true
	return ""


func attempt_was_calculated() -> bool:
	return _typed_burn


func check_orbit() -> void:
	if _locked or _aiming:
		return
	_locked = true
	_thrust = 0
	_set_controls_enabled(false)
	var result := LevelSim.evaluate_state(level, _pos, _vel)
	var passed := GoalEvaluator.check(level.goals, result)
	_log_attempt(result, passed)
	_orbiting = result.outcome == "orbit" and passed
	attempt_finished.emit(result)


## A new level starts a new mission; a retry (reset) keeps the history.
func setup(lv: Dictionary, skin_name: String) -> void:
	history.clear()
	super.setup(lv, skin_name)


## Ghost orbits of finished attempts, so you can compare what each burn did.
func visible_trails() -> Array:
	return history.recent(5).filter(func(e): return e.resolved)


func _log_attempt(result: Dictionary, passed: bool) -> void:
	var label := "No burn"
	var dv := 0.0
	if _burn_time > 0.0:
		dv = float(level.burn_accel) * _burn_time * (1.0 if _burn_dir > 0 else -1.0)
		label = "%s %.1f s  Δv %s" % ["Prograde" if _burn_dir > 0 else "Retrograde", _burn_time, Units.delta_v_text(dv)]
	label = _attempt_prefix() + label
	var path := OrbitMath.preview_points(level.planet.mu, level.planet.radius, _pos, _vel)
	history.add(label, path, {"dv": dv, "burn_time": _burn_time})
	history.resolve_last(AttemptLog.describe(result), passed)


## True once a passed orbit is being left to coast for effect.
func is_orbiting() -> bool:
	return _orbiting


func meerkat_position() -> Vector2:
	return _pos


func _set_controls_enabled(on: bool) -> void:
	if _btn_pro == null:
		return
	for b in [_btn_pro, _btn_retro, _btn_warp, _btn_check]:
		b.disabled = not on


func _cycle_warp() -> void:
	_warp_idx = (_warp_idx + 1) % _warps.size()
	_btn_warp.text = "Warp x%d" % int(_warps[_warp_idx])


func _physics_process(delta: float) -> void:
	if level.is_empty() or _aiming or (_locked and not _orbiting):
		return
	# Once the objective is met the orbit keeps going, at top warp, for effect.
	var thrust := 0 if _locked else _thrust
	if thrust != 0:
		_burned = true
	var factor: float = _warps.back() if _locked else (1.0 if thrust != 0 else _warps[_warp_idx])
	_acc += delta * factor
	var guard := 0
	while _acc >= LevelSim.BURN_DT and guard < 400:
		var s := LevelSim.burn_step(level.planet.mu, level.burn_accel, _pos, _vel, thrust, LevelSim.BURN_DT)
		_pos = s.pos
		_vel = s.vel
		_acc -= LevelSim.BURN_DT
		_time += LevelSim.BURN_DT
		if thrust != 0:
			_burn_time += LevelSim.BURN_DT
			if _auto_burn > 0.0:
				_auto_burn -= LevelSim.BURN_DT
				if _auto_burn <= 1e-6:
					thrust = 0  # the typed burn is done: coast for the rest of this frame
		guard += 1
	if _typed_burn and _auto_burn <= 1e-6 and _thrust != 0 and not _locked:
		end_thrust()


func _process(delta: float) -> void:
	_turn_rocket(delta)
	_tick_anim(delta, _desired_anim())
	queue_redraw()


## The rocket points prograde, and swings round to fire its engine retrograde.
func _turn_rocket(delta: float) -> void:
	if _vel.length() < 1.0:
		return
	var want := _vel.normalized() * (-1.0 if _thrust < 0 else 1.0)
	if _heading == Vector2.ZERO:
		_heading = want
		return
	_heading = _heading.slerp(want, 1.0 - exp(-delta * 9.0)).normalized()


## The rocket's current heading on screen.
func rocket_heading() -> Vector2:
	return _heading if _heading != Vector2.ZERO else _vel.normalized()


## Jetpack sparks while burning, a celebration after a pass, dazed after a miss.
func _desired_anim() -> String:
	if _aiming:
		return "idle"
	if _locked:
		if history.entries.is_empty() or not history.entries.back().passed:
			return "hit"
		return "jump" if _orbiting else "wave"
	return "move" if _thrust != 0 else "idle"


## What a subclass adds to every log line, e.g. the launch that came first.
func _attempt_prefix() -> String:
	return ""


## Drawn instead of the burn view while a subclass is aiming (does nothing here).
func _draw_aim() -> void:
	pass


func _draw() -> void:
	if level.is_empty():
		return
	if _aiming:
		_draw_aim()
		return
	var view := WorldView.from_frame(_frame, size - Vector2(0, 200))
	SceneDraw.background(self, size, _stars)
	SceneDraw.planet(self, view, level)
	SceneDraw.goal_and_story(self, view, level)
	var mu: float = level.planet.mu
	var radius: float = level.planet.radius
	var labelled: bool = level.phase != "play"
	for e in visible_trails():
		SceneDraw.path(self, view, e.path, Color(Palette.GOOD if e.passed else Palette.BAD, 0.3), 2.0)
	var pts := OrbitMath.preview_points(mu, radius, _pos, _vel)
	if level.preview == "full":
		SceneDraw.path(self, view, pts, Palette.PREVIEW, 2.5)
		if level.markers:
			SceneDraw.apsis_markers(self, view, level, _pos, _vel, labelled)
	elif level.preview == "fading" and _thrust != 0:
		SceneDraw.path(self, view, pts, Color(1, 1, 1, 0.5), 2.5)
	var at := view.to_screen(_pos)
	var dir := _vel.normalized()
	# The engine only lights once the rocket has swung round to face the burn.
	var lined_up := rocket_heading().dot(dir * (-1.0 if _thrust < 0 else 1.0)) > 0.9
	Rocket.draw(self, at, rocket_heading(), skin, 1.0 if _thrust != 0 and lined_up else 0.0, true, _anim_t)
	draw_line(at + dir * 84.0, at + dir * 122.0, Palette.GOOD, 4.0, true)
	SceneDraw.text(self, at + dir * 128.0, "PRO", 22, Palette.GOOD)
	var el := OrbitMath.elements(mu, _pos, _vel)
	SceneDraw.text(self, Vector2(24, 44), "T+ %d s    Speed %s" % [roundi(_time), Units.speed_text(_vel.length())], 30)
	# A gauge of the orbit you have right now (not a prediction), so it is always shown.
	var gauge := "Highest %s    Lowest %s" % [_alt(el.apoapsis - radius), _alt(el.periapsis - radius)]
	if _burn_time > 0.0:
		# Δv spent so far this attempt: burn time × engine acceleration.
		gauge += "    Δv used %d m/s" % roundi(_burn_time * level.burn_accel)
	SceneDraw.text(self, Vector2(24, 84), gauge, 28, Palette.MUTED)
	SceneDraw.history_panel(self, history, 140.0)


func _alt(metres: float) -> String:
	return "unbounded" if is_inf(metres) else "%.0f km" % (metres / 1000.0)
