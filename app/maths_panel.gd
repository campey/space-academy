class_name MathsPanel
extends PanelContainer
## "Mission maths" and the flight computer, under the game. Shows the recipe for
## the level (the answer only in guided levels), a live line of what the current
## aim would do, and fields to type exact numbers. Tap the header to fold it away.

var _level: Dictionary = {}
var _game: MiniGame
var _recipe: Dictionary = {}
var _mode := "substitute"
var _open := false
var _toggle: Button
var _body: VBoxContainer
var _lines: Array = []
var _live: Label
var _msg: Label
var _launch_row: HBoxContainer
var _burn_row: HBoxContainer
var _speed: LineEdit
var _angle: LineEdit
var _secs: LineEdit


func setup(level: Dictionary, game: MiniGame) -> void:
	_level = level
	_game = game
	_recipe = MissionMaths.recipe(level)
	_mode = MissionMaths.mode_for(level)
	_build()
	set_open(_mode == "live")


func is_open() -> bool:
	return _open


func set_open(on: bool) -> void:
	_open = on
	if _body != null:
		_body.visible = on
	if _toggle != null:
		_toggle.text = ("Mission maths  ▾" if on else "Mission maths  ▸")


## Everything currently written in the panel (for tests).
func shown_text() -> String:
	var parts: Array = [_toggle.text]
	for l in _lines:
		parts.append(l.text)
	return "\n".join(parts)


func type_launch(speed: float, angle: float) -> void:
	var err: String = _game.launch_typed(speed, angle)
	_msg.text = err


func type_burn(seconds: float, dir: String) -> void:
	var err: String = _game.burn_typed(seconds, dir)
	_msg.text = err


func _build() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Palette.SPACE_2, 1.0)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(14)
	sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(2)
	add_theme_stylebox_override("panel", sb)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var bottom := -12.0 if _level.control == "slingshot" else -212.0
	offset_left = 12.0
	offset_right = -12.0
	offset_bottom = bottom
	offset_top = bottom
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	_toggle = Button.new()
	_toggle.flat = true
	_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_toggle.add_theme_font_size_override("font_size", 28)
	_toggle.add_theme_color_override("font_color", Palette.ACCENT)
	_toggle.pressed.connect(func(): set_open(not _open))
	col.add_child(_toggle)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 2)
	col.add_child(_body)
	var all: Array = MissionMaths.lines(_recipe, _mode)
	for i in range(1, all.size()):
		var text: String = all[i]
		var l := Label.new()
		l.text = text
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 24)
		var colour := Palette.TEXT
		if i <= _recipe.given.size():
			colour = Palette.MUTED
		elif text.begins_with("   "):
			colour = Color("8cc0f0")
		elif text.begins_with("Answer") or text.begins_with("No target") or text.begins_with("Plug"):
			colour = Palette.GOOD
		l.add_theme_color_override("font_color", colour)
		_body.add_child(l)
		_lines.append(l)
	_live = Label.new()
	_live.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live.add_theme_font_size_override("font_size", 24)
	_live.add_theme_color_override("font_color", Palette.ACCENT)
	_body.add_child(_live)
	var fc := Label.new()
	fc.text = "Flight computer: type exact numbers. Right first time = Calculated!"
	fc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fc.add_theme_font_size_override("font_size", 22)
	fc.add_theme_color_override("font_color", Palette.MUTED)
	_body.add_child(fc)
	_launch_row = HBoxContainer.new()
	_launch_row.add_theme_constant_override("separation", 8)
	_speed = _field("m/s", "Δv")
	_angle = _field("°", "angle")
	_launch_row.add_child(_speed)
	_launch_row.add_child(_angle)
	var go := _small_button("Launch")
	go.pressed.connect(func(): type_launch(_speed.text.to_float(), _angle.text.to_float()))
	_launch_row.add_child(go)
	_body.add_child(_launch_row)
	_burn_row = HBoxContainer.new()
	_burn_row.add_theme_constant_override("separation", 8)
	_secs = _field("s", "burn time")
	_burn_row.add_child(_secs)
	var pro := _small_button("Burn pro")
	pro.pressed.connect(func(): type_burn(_secs.text.to_float(), "prograde"))
	var retro := _small_button("Burn retro")
	retro.pressed.connect(func(): type_burn(_secs.text.to_float(), "retrograde"))
	_burn_row.add_child(pro)
	_burn_row.add_child(retro)
	_body.add_child(_burn_row)
	_msg = Label.new()
	_msg.add_theme_font_size_override("font_size", 22)
	_msg.add_theme_color_override("font_color", Palette.BAD)
	_body.add_child(_msg)
	_update_rows()


func _field(unit: String, hint: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = "%s (%s)" % [hint, unit]
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.custom_minimum_size = Vector2(0, 70)
	e.add_theme_font_size_override("font_size", 26)
	return e


func _small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(170, 70)
	b.add_theme_font_size_override("font_size", 24)
	return b


func _update_rows() -> void:
	var aiming := false
	if _game is LaunchBurnGame:
		aiming = _game.is_aiming()
	elif _game is SlingshotGame:
		aiming = true
	_launch_row.visible = aiming
	_burn_row.visible = not aiming


func _process(_delta: float) -> void:
	if _game == null or not is_instance_valid(_game):
		return
	_update_rows()
	if _mode == "live" and _game.has_method("current_aim") and _launch_row.visible:
		var aim: Vector2 = _game.current_aim()
		_live.text = MissionMaths.live_line(_level, aim) if aim.length() > 1.0 else "Pull back to see what your aim would do."
	else:
		_live.text = ""
