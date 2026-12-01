class_name LessonPlayer
extends Control
## Runs one lesson: play levels, the naming card, apply levels, the repack level.

signal closed
signal attempt_scored(skill: String, passed: bool)
signal extra_credit(lesson_id: String, calculated: int)
signal lesson_completed(lesson_id: String, stars: int, go_next: bool)

var _lesson: Dictionary = {}
var _skin := "meerkat"
var _session: LessonSession
var _attempts := 0
var _game: MiniGame
var _maths: MathsPanel
var _calculated := 0
var _step_count := 0
var _step_index := 0
enum Mode { LEVEL, LEVEL_PASSED, LEVEL_FAILED, CARD, SUMMARY }
var _mode := Mode.LEVEL

var _title: Label
var _progress: Label
var _story: Label
var _prompt: Label
var _hint: Label
var _stage: Control
var _status: Label
var _primary: Button
var _stars_row: StarRow
var _secondary: Button
var _has_next := false
var _go_next_on_primary := false


func _ready() -> void:
	_build_ui()


func start(lesson: Dictionary, skin_name: String, has_next: bool = false) -> void:
	_has_next = has_next
	_lesson = lesson
	_skin = skin_name
	_session = LessonSession.new(lesson)
	_step_count = _session.step_count()
	_step_index = 0
	_mode = Mode.LEVEL
	_calculated = 0
	_title.text = ("%d. %s" % [int(lesson.order), lesson.title]) if int(lesson.order) > 0 else lesson.title
	_show_step()


func current_game() -> MiniGame:
	return _game


func primary_button() -> Button:
	return _primary


func maths_panel() -> MathsPanel:
	return _maths


func title_text() -> String:
	return _title.text


## Whichever button on the summary screen goes back to the map.
func leave_button() -> Button:
	return _secondary if _secondary.visible else _primary


func is_finished() -> bool:
	return _session != null and _session.finished


func is_summary() -> bool:
	return _mode == Mode.SUMMARY


func prompt_text() -> String:
	return _prompt.text


## The mission line for the current level ("" on cards).
func story_text() -> String:
	return _story.text


func current_kind() -> String:
	return _session.current().kind


func status_text() -> String:
	return _status.text


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Palette.SPACE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var top := HBoxContainer.new()
	col.add_child(top)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(func(): closed.emit())
	top.add_child(back)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_title)
	_progress = Label.new()
	_progress.add_theme_color_override("font_color", Palette.MUTED)
	top.add_child(_progress)

	_story = Label.new()
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.add_theme_font_size_override("font_size", 32)
	_story.add_theme_color_override("font_color", Palette.ACCENT)
	col.add_child(_story)
	_prompt = Label.new()
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.add_theme_font_size_override("font_size", 42)
	col.add_child(_prompt)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_color_override("font_color", Palette.MUTED)
	col.add_child(_hint)

	_stage = Control.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	col.add_child(_stage)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(0, 90)
	col.add_child(_status)
	_stars_row = StarRow.new()
	_stars_row.visible = false
	col.add_child(_stars_row)
	_primary = Button.new()
	_primary.custom_minimum_size = Vector2(0, 110)
	_primary.visible = false
	_primary.add_theme_font_size_override("font_size", 40)
	_primary.pressed.connect(_on_primary)
	col.add_child(_primary)
	_secondary = Button.new()
	_secondary.custom_minimum_size = Vector2(0, 90)
	_secondary.visible = false
	_secondary.add_theme_font_size_override("font_size", 34)
	_secondary.pressed.connect(func(): lesson_completed.emit(_lesson.id, _session.lesson_stars(), false))
	col.add_child(_secondary)


func _clear_stage() -> void:
	for c in _stage.get_children():
		c.queue_free()
		_stage.remove_child(c)
	_game = null
	_maths = null


func _show_step() -> void:
	_clear_stage()
	_status.text = ""
	_story.text = ""
	_stars_row.visible = false
	_primary.visible = false
	_secondary.visible = false
	_go_next_on_primary = false
	if _mode == Mode.SUMMARY:
		_show_summary()
		return
	_progress.text = "%d / %d" % [_step_index + 1, _step_count]
	var cur := _session.current()
	if cur.kind == "level":
		_show_level(cur)
	else:
		_show_card(cur)


func _show_level(level: Dictionary) -> void:
	_mode = Mode.LEVEL
	_attempts = 0
	_story.text = level.get("story", {}).get("text", "")
	_prompt.text = level.prompt
	_hint.text = level.hint
	match level.control:
		"slingshot":
			_game = SlingshotGame.new()
		"slingshot_burn":
			_game = LaunchBurnGame.new()
		_:
			_game = BurnGame.new()
	_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_game)
	_game.setup(level, _skin)
	_game.attempt_finished.connect(_on_attempt.bind(level))
	_maths = MathsPanel.new()
	_stage.add_child(_maths)
	_maths.setup(level, _game)


## The briefing, the naming card and the recap share one layout.
func _show_card(step: Dictionary) -> void:
	_mode = Mode.CARD
	_hint.text = ""
	var heading := ""
	var big := ""
	var body := ""
	var points: Array = []
	var anim := "idle"
	match step.kind:
		"intro":
			_prompt.text = "Mission briefing"
			big = step.intro.title
			body = step.intro.body
			_primary.text = "Let's go"
		"recap":
			_prompt.text = "What we learned"
			big = step.recap.title
			points = step.recap.points
			_primary.text = "Finish"
			anim = "wave"
		_:
			_prompt.text = "New word"
			big = step.card.term
			body = step.card.body
			_primary.text = "Got it"
			anim = "action"
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	var art := CardArt.new()
	art.skin = _skin
	art.anim = anim
	art.custom_minimum_size = Vector2(0, 340 if not points.is_empty() else 440)
	box.add_child(art)
	var term := Label.new()
	term.text = big
	term.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	term.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	term.add_theme_font_size_override("font_size", 76 if step.kind == "card" else 52)
	term.add_theme_color_override("font_color", Palette.ACCENT)
	box.add_child(term)
	if body != "":
		var label := Label.new()
		label.text = body
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 36)
		box.add_child(label)
	for pt in points:
		box.add_child(_bullet(pt))
	_stage.add_child(box)
	_primary.visible = true


func _bullet(text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var dot := ColorRect.new()
	dot.color = Palette.GOOD
	dot.custom_minimum_size = Vector2(14, 14)
	dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 12)
	var dot_col := VBoxContainer.new()
	dot_col.add_child(pad)
	dot_col.add_child(dot)
	row.add_child(dot_col)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 34)
	row.add_child(label)
	return row


func _show_summary() -> void:
	var stars := _session.lesson_stars()
	_progress.text = "Done"
	_prompt.text = "Lesson complete!"
	_hint.text = _lesson.concept
	_status.text = "%d of 3 stars" % stars
	if _calculated > 0:
		_status.text += "   Extra credit: %d calculated" % _calculated
	extra_credit.emit(_lesson.id, _calculated)
	_status.add_theme_color_override("font_color", Palette.GOOD)
	_stars_row.value = stars
	_stars_row.visible = true
	var art := CardArt.new()
	art.skin = _skin
	art.anim = "jump"
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(art)
	if _has_next:
		_primary.text = "Next lesson"
		_go_next_on_primary = true
		_secondary.text = "Back to the map"
		_secondary.visible = true
	else:
		_primary.text = "Back to the map"
	_primary.visible = true


func _on_attempt(result: Dictionary, level: Dictionary) -> void:
	_attempts += 1
	attempt_scored.emit(level.get("skill", _lesson.get("skill", "")), GoalEvaluator.check(level.goals, result))
	if GoalEvaluator.check(level.goals, result):
		var stars := LevelSim.stars_for(level, _attempts)
		_session.submit_level(true, stars)
		_status.text = "Nice! %d star%s" % [stars, "" if stars == 1 else "s"]
		if _attempts == 1 and _game.attempt_was_calculated():
			_calculated += 1
			_status.text += "  Calculated! Extra credit."
		_status.add_theme_color_override("font_color", Palette.GOOD)
		_stars_row.value = stars
		_stars_row.visible = true
		_primary.text = "Continue"
		_mode = Mode.LEVEL_PASSED
	else:
		_status.text = GoalEvaluator.describe_failure(level.goals, result)
		_status.add_theme_color_override("font_color", Palette.BAD)
		_primary.text = "Try again"
		_mode = Mode.LEVEL_FAILED
	_primary.visible = true


func _on_primary() -> void:
	match _mode:
		Mode.SUMMARY:
			lesson_completed.emit(_lesson.id, _session.lesson_stars(), _go_next_on_primary)
		Mode.LEVEL_FAILED:
			_status.text = ""
			_primary.visible = false
			_mode = Mode.LEVEL
			_game.reset()
		Mode.LEVEL_PASSED:
			# The session already advanced when the level was passed: show what is next.
			_step_index += 1
			if _session.finished:
				_mode = Mode.SUMMARY
			_show_step()
		Mode.CARD:
			_session.acknowledge_card()
			_step_index += 1
			if _session.finished:
				_mode = Mode.SUMMARY
			_show_step()
