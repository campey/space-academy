extends Control
## Root: shows the lesson map and runs lessons.

const LESSON_DIR := "res://lessons/unit1"
const BRANDING_PATH := "res://branding/branding.json"

var branding: Dictionary = {}
var lessons: Array = []
var errors: Array = []
var store: ProgressStore
var store_path := "user://progress.json"
var _map: LessonMap
var _player: LessonPlayer
var _open_index := -1


func _ready() -> void:
	theme = _make_theme()
	branding = _load_branding()
	var lib := LessonLibrary.load_all(LESSON_DIR)
	lessons = lib.lessons
	errors = lib.errors
	store = ProgressStore.new(store_path)
	store.load_from_disk()
	show_map()


func show_map() -> void:
	_free_screens()
	_map = LessonMap.new()
	add_child(_map)
	_map.build(branding, lessons, store, store.skin, errors)
	_map.lesson_selected.connect(open_lesson)
	_map.skin_toggled.connect(_toggle_skin)


func open_lesson(index: int) -> void:
	_free_screens()
	_open_index = index
	_player = LessonPlayer.new()
	add_child(_player)
	_player.start(lessons[index], store.skin, index + 1 < lessons.size())
	_player.closed.connect(show_map)
	_player.attempt_scored.connect(_on_attempt_scored)
	_player.lesson_completed.connect(_on_lesson_completed)


func current_player() -> LessonPlayer:
	return _player


## Remember how each skill is going, for spaced review later.
func _on_attempt_scored(skill: String, passed: bool) -> void:
	if skill == "":
		return
	store.memory.record(skill, passed, Time.get_unix_time_from_system())
	store.save()


func _on_lesson_completed(lesson_id: String, stars: int, go_next: bool) -> void:
	store.record(lesson_id, stars)
	store.save()
	var next := _open_index + 1
	if go_next and next < lessons.size():
		open_lesson(next)
	else:
		show_map()


## The Android back button: leave a lesson for the map. Returns false when
## there is nothing to go back to, so the caller can quit the app.
func handle_back() -> bool:
	if _player != null and is_instance_valid(_player):
		show_map()
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not handle_back():
		get_tree().quit()


func _toggle_skin() -> void:
	store.skin = "kitten" if store.skin == "meerkat" else "meerkat"
	store.save()
	show_map()


func _free_screens() -> void:
	_open_index = -1 if _player == null else _open_index
	for n in [_map, _player]:
		if n != null and is_instance_valid(n):
			n.queue_free()
			remove_child(n)
	_map = null
	_player = null


func _load_branding() -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(BRANDING_PATH)) == OK and typeof(json.data) == TYPE_DICTIONARY:
		return json.data
	return {"app_name": "Space Academy", "tagline": ""}


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 32
	t.set_color("font_color", "Label", Palette.TEXT)
	t.set_color("font_color", "Button", Palette.TEXT)
	t.set_color("font_disabled_color", "Button", Palette.MUTED)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Palette.SPACE_2
	normal.set_corner_radius_all(18)
	normal.set_content_margin_all(14)
	normal.border_color = Color(1, 1, 1, 0.12)
	normal.set_border_width_all(2)
	var pressed := normal.duplicate()
	pressed.bg_color = Color("2a3566")
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.1, 0.12, 0.22, 0.7)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", normal)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	return t
