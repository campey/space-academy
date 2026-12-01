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
var _frame: Dictionary = {}
var _stars: Array = []
var history := AttemptLog.new()
var _orbiting := false
var _typed := false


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
	_typed = false
	_view_radius = LevelSim.view_radius(level)
	_frame = LevelSim.view_frame(level)
	queue_redraw()


## Launch with a velocity in m/s (screen frame: prograde is right, radial is up).
func launch(vel: Vector2) -> void:
	var pos := LevelSim.start_pos(level)
	_flight = OrbitMath.preview_points(level.planet.mu, level.planet.radius, pos, vel)
	_result = LevelSim.evaluate_state(level, pos, vel)
	var angle := LevelSim.launch_angle_deg(vel)
	history.add("%d°  Δv %s" % [roundi(angle), Units.speed_text(vel.length())], _flight,
		{"speed": vel.length(), "angle_deg": angle})
	_flight_t = 0.0
	_orbiting = false
	_typed = false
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


## Launch with typed numbers (the flight computer): speed in m/s and angle in
## degrees up from forwards (90 is straight up, 180 straight back). Returns an
## error message, or "" if it launched.
func launch_typed(speed: float, angle_deg: float) -> String:
	if _state != State.IDLE and _state != State.DRAGGING:
		return "Wait for this flight to finish."
	if speed <= 0.0:
		return "The Δv needs to be more than 0."
	if speed > float(level.max_speed) + 0.5:
		return "Too much Δv: this slingshot's max is %s m/s." % MissionMaths._n(level.max_speed)
	var a := deg_to_rad(angle_deg)
	launch(LevelSim.velocity_from(speed * cos(a), speed * sin(a)))
	_typed = true
	_pull = Vector2.ZERO
	return ""


func attempt_was_calculated() -> bool:
	return _typed


## The launch velocity of the current pull while aiming, else zero.
func current_aim() -> Vector2:
	return pull_to_velocity(_pull) if _state == State.DRAGGING else Vector2.ZERO


func apply_reference() -> void:
	launch(LevelSim.velocity_from(level.reference.prograde, level.reference.radial))


func pull_to_velocity(pull: Vector2) -> Vector2:
	return LevelSim.pull_to_velocity(pull, MAX_PULL_PX, float(level.max_speed))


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
	_tick_anim(delta, _desired_anim())
	queue_redraw()


## What the meerkit is doing: waiting, whooping through the air, celebrating a
## pass (jumping if it is in orbit) or dazed after a miss.
func _desired_anim() -> String:
	match _state:
		State.FLYING:
			return "jump"
		State.DONE:
			if history.entries.is_empty() or not history.entries.back().passed:
				return "hit"
			return "jump" if _orbiting else "wave"
	return "idle"


## Which way the rocket is flying now (screen and world share axes).
func _flight_heading() -> Vector2:
	if _flight.size() < 2:
		return LevelSim.start_pos(level).normalized()
	var f := float(_flight.size() - 1) * clampf(_flight_t, 0.0, 1.0)
	var i := mini(floori(f), _flight.size() - 2)
	return (_flight[i + 1] - _flight[i]).normalized()


## The rocket at rest, in the sling, or flying. Shared with LaunchBurnGame.
static func draw_sling(ci: CanvasItem, origin: Vector2, up: Vector2, pull: Vector2, vel: Vector2, skin: String) -> void:
	var rest := Rocket.standing_centre(origin, up)
	var at := rest + pull
	var heading := vel.normalized() if vel.length() > 1.0 else up
	var tail := at + heading * (Rocket.BASE * Rocket.LENGTH)
	var side := up.orthogonal()
	ci.draw_line(origin + side * 34.0 + up * 26.0, tail, Palette.ACCENT, 5.0, true)
	Rocket.draw(ci, at, heading, skin)
	ci.draw_line(origin - side * 34.0 + up * 26.0, tail, Palette.ACCENT, 5.0, true)


func _view() -> WorldView:
	return WorldView.from_frame(_frame, size)


func _origin() -> Vector2:
	return _view().to_screen(LevelSim.start_pos(level))


func _draw() -> void:
	if level.is_empty():
		return
	var view := _view()
	SceneDraw.background(self, size, _stars)
	SceneDraw.planet(self, view, level)
	SceneDraw.goal_and_story(self, view, level)
	var origin := view.to_screen(LevelSim.start_pos(level))
	var mu: float = level.planet.mu
	var radius: float = level.planet.radius
	var labelled: bool = level.phase != "play"
	var ms := 46.0
	var up := LevelSim.start_pos(level).normalized()
	for e in visible_trails():
		var c := Palette.GOOD if e.passed else Palette.BAD
		SceneDraw.path(self, view, e.path, Color(c, 0.3), 2.0)
	match _state:
		State.IDLE:
			Rocket.draw_boarding(self, origin, up, skin, _board_t, ms)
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
			draw_sling(self, origin, up, _pull, vel, skin)
			SceneDraw.angle_gauge(self, origin, vel)
			SceneDraw.text(self, Vector2(24, 48), "Angle %d°    Δv %s" % [roundi(LevelSim.launch_angle_deg(vel)), Units.speed_text(vel.length())], 32)
		State.FLYING, State.DONE:
			SceneDraw.path(self, view, _flight, Color(1, 1, 1, 0.45), 2.0, 1.0 if _orbiting else _flight_t)
			_draw_rocket_in_flight(view, ms)
	SceneDraw.history_panel(self, history, 100.0)


## Flying nose-first along the path. After touching down: upright with the
## meerkit hopping out to wave if it hit the target, nose-down in the sand if not.
func _draw_rocket_in_flight(view: WorldView, ms: float) -> void:
	var at := view.to_screen(meerkat_position())
	var landed: bool = _state == State.DONE and _result.get("outcome") == "crashed"
	if not landed:
		Rocket.draw(self, at, _flight_heading(), skin)
		return
	var up := meerkat_position().normalized()
	var side := -up.orthogonal()
	var passed: bool = not history.entries.is_empty() and history.entries.back().passed
	if passed:
		Rocket.draw(self, Rocket.standing_centre(at, up), up, skin, 0.0, false)
	else:
		var dir := _flight_heading()
		Rocket.draw(self, at - dir * (0.34 * Rocket.LENGTH), dir, skin, 0.0, false)
		side = side if side.dot(dir) > 0.0 else -side  # hop out ahead of the buried nose, clear of the tail
	Mascot.draw_at(self, at + side * (Rocket.LENGTH * 0.62) + up * (ms * 1.45), ms, skin, _anim, _anim_t)
