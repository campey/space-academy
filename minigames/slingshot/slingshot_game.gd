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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_stars = SceneDraw.make_stars(70, 7)


func _on_setup() -> void:
	_state = State.IDLE
	_pull = Vector2.ZERO
	_flight = PackedVector2Array()
	_flight_t = 0.0
	_view_radius = LevelSim.view_radius(level)
	queue_redraw()


## Launch with a velocity in m/s (screen frame: prograde is right, radial is up).
func launch(vel: Vector2) -> void:
	var pos := LevelSim.start_pos(level)
	_flight = OrbitMath.preview_points(level.planet.mu, level.planet.radius, pos, vel)
	_result = LevelSim.evaluate_state(level, pos, vel)
	_flight_t = 0.0
	_state = State.FLYING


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
			attempt_finished.emit(_result)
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
	match _state:
		State.IDLE:
			Mascot.draw_at(self, origin, ms, skin)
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
			var at := origin + _pull
			draw_line(origin + Vector2(-26, 8), at, Palette.ACCENT, 5.0, true)
			draw_line(origin + Vector2(26, 8), at, Palette.ACCENT, 5.0, true)
			Mascot.draw_at(self, at, ms, skin)
			SceneDraw.text(self, Vector2(24, 48), "Speed %d m/s" % roundi(vel.length()), 32)
		State.FLYING, State.DONE:
			SceneDraw.path(self, view, _flight, Color(1, 1, 1, 0.45), 2.0, _flight_t)
			var idx := int(float(_flight.size() - 1) * _flight_t)
			Mascot.draw_at(self, view.to_screen(_flight[idx]), ms, skin)
