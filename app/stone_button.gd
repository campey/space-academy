class_name StoneButton
extends Button
## One lesson on the path: a round stepping stone.

const SIZE := 150.0

var lesson_index := 0
var state := "locked"  # locked, open or done
var kind := "lesson"  # lesson, practice, review or final


func setup(index: int, label: String, lesson_state: String, node_kind: String = "lesson") -> void:
	lesson_index = index
	state = lesson_state
	kind = node_kind
	text = label
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	disabled = state == "locked"
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override("font_size", 60)
	var fill := Color("1b2247")
	var edge := Color(1, 1, 1, 0.12)
	match state:
		"open":
			match kind:
				"practice":
					fill = Color("2a7f8f")
					edge = Color("7fd6e6")
				"review":
					fill = Color("6a4fb3")
					edge = Color("b9a4f0")
				"final":
					fill = Color("c28a1a")
					edge = Color("ffd88a")
				_:
					fill = Color("3b6ea5")
					edge = Palette.PLANET_EDGE
		"done":
			fill = Color("e3a920") if kind == "final" else Color("2f9e6b")
			edge = Color("fff0b0") if kind == "final" else Color("9af0c4")
	for style in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill.lightened(0.15) if style == "pressed" else fill
		sb.set_corner_radius_all(int(SIZE / 2.0))
		sb.set_border_width_all(6)
		sb.border_color = edge
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 12
		sb.shadow_offset = Vector2(0, 8)
		add_theme_stylebox_override(style, sb)
	add_theme_color_override("font_color", Palette.TEXT)
	add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
