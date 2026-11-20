class_name LessonPath
extends Control
## The winding path of lesson stones for a module. The meerkat waits next to the
## lesson to do next, and a ring pulses around its stone.

signal stone_pressed(index: int)

const STEP := 300.0
const TOP := 150.0

var current_index := 0
var _lessons: Array = []
var _stones: Array = []
var _labels: Array = []
var _stars: Array = []
var _points: Array = []
var _skin := "meerkat"
var _done: Array = []
var _time := 0.0


func build(nodes: Array, store: ProgressStore, skin: String) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_lessons = nodes
	_skin = skin
	_stones.clear()
	_labels.clear()
	_stars.clear()
	_done.clear()
	var ids: Array = nodes.map(func(n): return n.id)
	current_index = _first_to_do(ids, store)
	for i in nodes.size():
		var lesson: Dictionary = nodes[i]
		var st := store.stars(lesson.id)
		var unlocked := store.is_unlocked(ids, i)
		var stone := StoneButton.new()
		stone.setup(i, _stone_label(lesson), "done" if st > 0 else ("open" if unlocked else "locked"), lesson.kind)
		stone.pressed.connect(func(): stone_pressed.emit(i))
		add_child(stone)
		_stones.append(stone)
		_done.append(st > 0)
		var label := Label.new()
		label.text = lesson.title
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 30)
		label.add_theme_color_override("font_color", Palette.TEXT if unlocked else Palette.MUTED)
		label.size = Vector2(330, 40)
		var backing := StyleBoxFlat.new()
		backing.bg_color = Color(Palette.SPACE, 0.6)
		backing.set_corner_radius_all(14)
		label.add_theme_stylebox_override("normal", backing)
		add_child(label)
		_labels.append(label)
		var row := StarRow.new()
		row.value = st
		row.size = Vector2(150, 44)
		row.visible = unlocked
		add_child(row)
		_stars.append(row)
	_layout()


## "3" for the third lesson; P, R and F for practice, review and the final challenge.
func _stone_label(node: Dictionary) -> String:
	match node.kind:
		"practice":
			return "P"
		"review":
			return "R"
		"final":
			return "F"
	return str(int(node.order))


## The first unlocked lesson without a star, or the last lesson once all are done.
func _first_to_do(ids: Array, store: ProgressStore) -> int:
	for i in ids.size():
		if store.is_unlocked(ids, i) and store.stars(ids[i]) == 0:
			return i
	return maxi(ids.size() - 1, 0)


func stone_count() -> int:
	return _stones.size()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	var width := size.x if size.x > 0.0 else 1080.0
	_points = PathLayout.positions(_lessons.size(), width, TOP, STEP)
	custom_minimum_size.y = PathLayout.content_height(_points, 260.0)
	for i in _stones.size():
		var c: Vector2 = _points[i]
		_stones[i].position = c - Vector2(StoneButton.SIZE, StoneButton.SIZE) * 0.5
		_labels[i].position = c + Vector2(-165.0, StoneButton.SIZE * 0.5 + 14.0)
		_stars[i].position = c + Vector2(-75.0, StoneButton.SIZE * 0.5 + 54.0)
	queue_redraw()


func current_point() -> Vector2:
	return _points[current_index] if current_index < _points.size() else Vector2.ZERO


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	# Dashed trail between stones, bright where the player has already been.
	for i in range(_points.size() - 1):
		var col := Color(Palette.GOOD, 0.75) if _done[i] else Color(1, 1, 1, 0.22)
		draw_dashed_line(_points[i], _points[i + 1], col, 6.0, 20.0, true)
	if _points.is_empty():
		return
	var c: Vector2 = current_point()
	var pulse := 10.0 + 6.0 * sin(_time * 3.2)
	draw_arc(c, StoneButton.SIZE * 0.5 + pulse, 0.0, TAU, 56, Color(Palette.ACCENT, 0.9), 5.0, true)
	# The meerkat waits on the side with the most room, bobbing.
	var side := -1.0 if c.x > size.x * 0.5 else 1.0
	var bob := sin(_time * 2.4) * 6.0
	Mascot.draw_at(self, c + Vector2(side * 165.0, -10.0 + bob), 44.0, _skin, "wave", _time)
