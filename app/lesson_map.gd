class_name LessonMap
extends Control
## The lesson list: stars per lesson, locked until the one before has a star.

signal lesson_selected(index: int)
signal skin_toggled


func build(branding: Dictionary, lessons: Array, store: ProgressStore, skin: String, errors: Array) -> void:
	for c in get_children():
		c.queue_free()
		remove_child(c)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Palette.SPACE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	var art := CardArt.new()
	art.skin = skin
	art.custom_minimum_size = Vector2(0, 230)
	col.add_child(art)
	var title := Label.new()
	title.text = branding.get("app_name", "Space Academy")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	col.add_child(title)
	var tag := Label.new()
	tag.text = "%s\nUnit 1: Orbital basics" % branding.get("tagline", "")
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_color_override("font_color", Palette.MUTED)
	col.add_child(tag)

	if not errors.is_empty():
		var err := Label.new()
		err.text = "Lesson data problems:\n" + "\n".join(errors)
		err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		err.add_theme_color_override("font_color", Palette.BAD)
		col.add_child(err)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)

	var ids: Array = lessons.map(func(l): return l.id)
	for i in lessons.size():
		var lesson: Dictionary = lessons[i]
		var unlocked := store.is_unlocked(ids, i)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 150)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not unlocked
		b.text = "  %d. %s\n  %s" % [int(lesson.order), lesson.title, lesson.concept if unlocked else "Locked: earn a star on the lesson before"]
		b.add_theme_font_size_override("font_size", 30)
		b.pressed.connect(func(): lesson_selected.emit(i))
		var stars := StarRow.new()
		stars.value = store.stars(lesson.id)
		stars.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		stars.offset_left = -170.0
		stars.offset_right = -10.0
		stars.offset_top = -24.0
		stars.offset_bottom = 24.0
		b.add_child(stars)
		list.add_child(b)

	if store.all_complete(ids):
		var skin_btn := Button.new()
		skin_btn.text = "Skin: %s (tap to switch)" % skin
		skin_btn.custom_minimum_size = Vector2(0, 90)
		skin_btn.pressed.connect(func(): skin_toggled.emit())
		col.add_child(skin_btn)
