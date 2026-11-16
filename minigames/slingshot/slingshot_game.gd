class_name SlingshotGame
extends MiniGame
## Pull back anywhere on screen and let go. The pull sets launch speed and
## direction; the result is graded analytically from that launch state.

const MAX_PULL_PX := 300.0
const MIN_PULL_PX := 24.0
const FLIGHT_SECONDS := 2.6

enum State { IDLE, DRAGGING, FLYING, DONE }

var _state := State.IDLE
var _pull := Vector2.ZERO
var _flight := PackedVector2Array()
var _flight_t := 0.0
var _result: Dictionary = {}
var _view_radius := 300000.0
var _stars: Array = []
var history := AttemptLog.new()
var _orbiting := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_stars = SceneDraw.make_stars(70, 7)


## A retry keeps the history; a launch cut short is closed out so it never sits pending.
func reset() -> void:
	if history.has_pending():
		history.resolve_last(AttemptLog.describe(_result), GoalEvaluator.check(level.goals, _result))
	super.reset()


## Ghost trails of finished launches only: a flight in progress must not show where it ends.
func visible_trails() -> Array:
	return history.recent(5).filter(func(e): return e.resolved)


## A new level starts a new mission; a retry (reset) keeps the history.
func setup(lv: Dictionary, skin_name: String) -> void:
	history.clear()
	super.setup(lv, skin_name)


func _on_setup() -> void:
	_state = State.IDLE
	_pull = Vector2.ZERO
	_flight = PackedVector2Array()
	_flight_t = 0.0
	_orbiting = false
	_view_radius = LevelSim.view_radius(level)
	queue_redraw()


## Launch with a velocity in m/s (screen frame: prograde is right, radial is up).
func launch(vel: Vector2) -> void:
	var pos := LevelSim.start_pos(level)
	_flight = OrbitMath.preview_points(level.planet.mu, level.planet.radius, pos, vel)
	_result = LevelSim.evaluate_state(level, pos, vel)
	history.add(vel.length(), LevelSim.launch_angle_deg(vel), _flight)
	_flight_t = 0.0
	_orbiting = false
	_state = State.FLYING


## True once a launch that met the objective is a closed orbit: the meerkat
## then keeps circling for effect.
func is_orbiting() -> bool:
	return _orbiting


## Where the meerkat is now, in world metres (planet at the origin).
func meerkat_position() -> Vector2:
	if _flight.is_empty():
		return LevelSim.start_pos(level)
	var f := float(_flight.size() - 1) * clampf(_flight_t, 0.0, 1.0)
	var i := mini(floori(f), _flight.size() - 2)
	return _flight[i].lerp(_flight[i + 1], f - float(i)) if _flight.size() > 1 else _flight[0]


func apply_reference() -> void:
	launch(LevelSim.velocity_from(level.reference.prograde, level.reference.radial))


func pull_to_velocity(pull: Vector2) -> Vector2:
	return -pull.limit_length(MAX_PULL_PX) / MAX_PULL_PX * float(level.max_speed)


func _gui_input(event: InputEvent) -> void:
	if _state != State.IDLE and _state != State.DRAGGING:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _state == State.IDLE:
			_state = State.DRAGGING
			_pull = (event.position - _origin()).limit_length(MAX_PULL_PX)
		elif not event.pressed and _state == State.DRAGGING:
			_release()
	elif event is InputEventMouseMotion and _state == State.DRAGGING:
		_pull = (event.position - _origin()).limit_length(MAX_PULL_PX)


func _release() -> void:
	if _pull.length() < MIN_PULL_PX:
		_state = State.IDLE
		_pull = Vector2.ZERO
		return
	launch(pull_to_velocity(_pull))
	_pull = Vector2.ZERO


func _process(delta: float) -> void:
	if _state == State.FLYING:
		_flight_t += delta / FLIGHT_SECONDS
		if _flight_t >= 1.0:
			_flight_t = 1.0
			_state = State.DONE
			var passed := GoalEvaluator.check(level.goals, _result)
			history.resolve_last(AttemptLog.describe(_result), passed)
			_orbiting = _result.outcome == "orbit" and passed
			attempt_finished.emit(_result)
	elif _state == State.DONE and _orbiting:
		_flight_t = fposmod(_flight_t + delta / FLIGHT_SECONDS, 1.0)
	queue_redraw()


func _view() -> WorldView:
	return WorldView.fit(size, _view_radius)


func _origin() -> Vector2:
	return _view().to_screen(LevelSim.start_pos(level))


func _draw() -> void:
	if level.is_empty():
		return
	var view := _view()
	SceneDraw.background(self, size, _stars)
	SceneDraw.planet(self, view, level)
	SceneDraw.goal_markers(self, view, level)
	var origin := view.to_screen(LevelSim.start_pos(level))
	var mu: float = level.planet.mu
	var radius: float = level.planet.radius
	var labelled: bool = level.phase != "play"
	var ms := 34.0
	# Standing on the surface, not sunk into it, while aiming.
	var alt_px := (LevelSim.start_pos(level).length() - radius) * view.scale
	var lift := Vector2(0.0, -maxf(0.0, ms * 0.95 - alt_px))
	for e in visible_trails():
		var c := Palette.GOOD if e.passed else Palette.BAD
		SceneDraw.path(self, view, e.path, Color(c, 0.3), 2.0)
	match _state:
		State.IDLE:
			Mascot.draw_at(self, origin + lift, ms, skin)
			SceneDraw.text(self, Vector2(24, 48), "Pull back anywhere, then let go.", 30, Palette.MUTED)
		State.DRAGGING:
			var vel := pull_to_velocity(_pull)
			var pos := LevelSim.start_pos(level)
			var pts := OrbitMath.preview_points(mu, radius, pos, vel)
			if level.preview == "full":
				SceneDraw.path(self, view, pts, Palette.PREVIEW, 3.0)
				if level.markers:
					SceneDraw.apsis_markers(self, view, level, pos, vel, labelled)
			elif level.preview == "fading":
				SceneDraw.path(self, view, pts, Palette.PREVIEW, 3.0, 0.3, true)
			var at := origin + lift + _pull
			draw_line(origin + lift + Vector2(-26, 8), at, Palette.ACCENT, 5.0, true)
			draw_line(origin + lift + Vector2(26, 8), at, Palette.ACCENT, 5.0, true)
			Mascot.draw_at(self, at, ms, skin)
			_draw_angle_gauge(origin, vel)
			SceneDraw.text(self, Vector2(24, 48), "Angle %d°    Speed %s" % [roundi(LevelSim.launch_angle_deg(vel)), Units.speed_text(vel.length())], 32)
		State.FLYING, State.DONE:
			SceneDraw.path(self, view, _flight, Color(1, 1, 1, 0.45), 2.0, 1.0 if _orbiting else _flight_t)
			Mascot.draw_at(self, view.to_screen(meerkat_position()), ms, skin)
	_draw_history()


## A dashed horizon through the launch point and an arc up to the launch direction.
func _draw_angle_gauge(origin: Vector2, vel: Vector2) -> void:
	var reach := 150.0
	for i in 8:
		var x0 := -reach + i * (2.0 * reach / 8.0)
		if i % 2 == 0:
			draw_line(origin + Vector2(x0, 0), origin + Vector2(x0 + reach / 4.0, 0), Color(1, 1, 1, 0.5), 2.0)
	var ang := LevelSim.launch_angle_deg(vel)
	var screen_ang := -deg_to_rad(ang)
	draw_arc(origin, 90.0, minf(0.0, screen_ang), maxf(0.0, screen_ang), 24, Palette.ACCENT, 4.0, true)
	var mid := Vector2.from_angle(screen_ang * 0.5) * 118.0
	SceneDraw.text(self, origin + mid + Vector2(-6, 8), "%d°" % roundi(ang), 26, Palette.ACCENT)


## The last few launches on this level, newest first, just under the live
## angle and speed readout.
func _draw_history() -> void:
	var rows := history.recent(5)
	if rows.is_empty():
		return
	var line_h := 36.0
	var y := 140.0
	SceneDraw.text(self, Vector2(24, 100), "This mission", 24, Palette.MUTED)
	for e in rows:
		var dot := Palette.MUTED
		var outcome := "In flight..."
		if e.resolved:
			dot = Palette.GOOD if e.passed else Palette.BAD
			outcome = e.summary
		draw_circle(Vector2(34, y - 9), 8.0, dot)
		var line := "#%d  %d°  %s   %s" % [e.number, roundi(e.angle_deg), Units.speed_text(e.speed), outcome]
		SceneDraw.text(self, Vector2(56, y), line, 26, Palette.TEXT if e.passed else Palette.MUTED)
		y += line_h
