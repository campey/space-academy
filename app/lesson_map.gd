class_name LessonMap
extends Control
## The module screen: a galaxy with the lessons as stepping stones. Tap a stone to
## preview the lesson, then Start. Locked until the lesson before has a star.

signal lesson_selected(index: int)
signal skin_toggled

var _galaxy: GalaxyBackground
var _scroll: ScrollContainer
var _path: LessonPath
var _sheet: PanelContainer
var _sheet_title: Label
var _sheet_concept: Label
var _sheet_stars: StarRow
var _sheet_start: Button
var _sheet_index := -1
var _lessons: Array = []
var _store: ProgressStore


## `module` is { title, nodes } from ModuleLibrary.
func build(branding: Dictionary, module: Dictionary, store: ProgressStore, skin: String, errors: Array) -> void:
	var lessons: Array = module.nodes
	_store = store
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_lessons = lessons
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_galaxy = GalaxyBackground.new()
	_galaxy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_galaxy)

	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)

	col.add_child(_header(branding, module, store))

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_path = LessonPath.new()
	_path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_path)
	_path.build(lessons, store, skin)
	_path.stone_pressed.connect(_on_stone)

	var ids: Array = lessons.map(func(n): return n.id)
	if not errors.is_empty() or store.all_complete(ids):
		col.add_child(_footer(store, ids, skin, errors))

	_build_sheet()
	_scroll_to_current.call_deferred()


func _process(_delta: float) -> void:
	if _galaxy != null and _scroll != null:
		_galaxy.scroll = float(_scroll.scroll_vertical)


func _header(branding: Dictionary, module: Dictionary, store: ProgressStore) -> Control:
	var lessons: Array = module.nodes
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Palette.SPACE, 0.62)
	sb.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var title := Label.new()
	title.text = branding.get("app_name", "Space Academy")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	v.add_child(title)
	var done := 0
	for l in lessons:
		if store.stars(l.id) > 0:
			done += 1
	var sub := Label.new()
	sub.text = "Unit 1: %s  -  %d of %d done" % [module.title, done, lessons.size()]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Palette.MUTED)
	v.add_child(sub)
	return panel


func _footer(store: ProgressStore, ids: Array, skin: String, errors: Array) -> Control:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Palette.SPACE, 0.7)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	panel.add_child(v)
	if not errors.is_empty():
		var err := Label.new()
		err.text = "Lesson data problems:\n" + "\n".join(errors)
		err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		err.add_theme_color_override("font_color", Palette.BAD)
		v.add_child(err)
	if store.all_complete(ids):
		var skin_btn := Button.new()
		skin_btn.text = "Skin: %s (tap to switch)" % skin
		skin_btn.custom_minimum_size = Vector2(0, 90)
		skin_btn.pressed.connect(func(): skin_toggled.emit())
		v.add_child(skin_btn)
	return panel


func _build_sheet() -> void:
	_sheet = PanelContainer.new()
	_sheet.visible = false
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_sheet.offset_top = -300.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("151c3d")
	sb.set_corner_radius_all(28)
	sb.set_content_margin_all(26)
	sb.border_color = Color(1, 1, 1, 0.15)
	sb.set_border_width_all(2)
	_sheet.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_sheet.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_sheet_title = Label.new()
	_sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_title.add_theme_font_size_override("font_size", 44)
	top.add_child(_sheet_title)
	_sheet_stars = StarRow.new()
	top.add_child(_sheet_stars)
	_sheet_concept = Label.new()
	_sheet_concept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet_concept.add_theme_color_override("font_color", Palette.MUTED)
	v.add_child(_sheet_concept)
	_sheet_start = Button.new()
	_sheet_start.text = "Start"
	_sheet_start.custom_minimum_size = Vector2(0, 110)
	_sheet_start.add_theme_font_size_override("font_size", 42)
	_sheet_start.pressed.connect(func(): lesson_selected.emit(_sheet_index))
	v.add_child(_sheet_start)
	add_child(_sheet)


## Tap a stone to preview its lesson; tap the same stone again to close it.
func _on_stone(index: int) -> void:
	if _sheet.visible and _sheet_index == index:
		_sheet.visible = false
		return
	_sheet_index = index
	var lesson: Dictionary = _lessons[index]
	_sheet_title.text = ("%d. %s" % [int(lesson.order), lesson.title]) if lesson.kind == "lesson" else lesson.title
	_sheet_concept.text = lesson.blurb
	var calc := _store.calculated(lesson.id) if _store != null else 0
	if calc > 0:
		_sheet_concept.text += "\nExtra credit: %d calculated" % calc
	_sheet_stars.value = _path._stars[index].value
	_sheet_start.text = "Start" if _path._stars[index].value == 0 else "Play again"
	_sheet.visible = true


func _scroll_to_current() -> void:
	if _scroll == null or _path == null:
		return
	var y: float = _path.current_point().y
	_scroll.scroll_vertical = maxi(0, int(y - _scroll.size.y * 0.4))
