class_name ProgressStore
extends RefCounted
## Best star count per lesson, saved as JSON. A corrupt save is kept as
## "<path>.bak" and progress starts fresh instead of crashing the app.

const VERSION := 1

var _path: String
var _lessons: Dictionary = {}
var skin: String = "meerkat"
## How well each skill is remembered (see ConceptMemory).
var memory := ConceptMemory.new()
var _calculated := {}  # node id -> most levels calculated first time (extra credit)


func _init(path: String = "user://progress.json") -> void:
	_path = path


func load_from_disk() -> void:
	_lessons = {}
	skin = "meerkat"
	memory = ConceptMemory.new()
	_calculated = {}
	if not FileAccess.file_exists(_path):
		return
	var text := FileAccess.get_file_as_string(_path)
	var json := JSON.new()
	var parsed = json.data if json.parse(text) == OK else null
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("lessons")) != TYPE_DICTIONARY:
		_back_up_corrupt()
		return
	skin = str(parsed.get("skin", "meerkat"))
	if typeof(parsed.get("calculated")) == TYPE_DICTIONARY:
		for id in parsed.calculated:
			_calculated[str(id)] = maxi(int(parsed.calculated[id]), 0)
	if typeof(parsed.get("memory")) == TYPE_DICTIONARY:
		memory.from_dict(parsed.memory)
	for id in parsed.lessons:
		_lessons[str(id)] = clampi(int(parsed.lessons[id]), 0, 3)


func save() -> bool:
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f == null:
		push_warning("ProgressStore: cannot write %s" % _path)
		return false
	f.store_string(JSON.stringify({"version": VERSION, "lessons": _lessons, "skin": skin, "memory": memory.to_dict(), "calculated": _calculated}))
	f.close()
	return true


func stars(lesson_id: String) -> int:
	return _lessons.get(lesson_id, 0)


func record(lesson_id: String, stars_earned: int) -> void:
	_lessons[lesson_id] = maxi(stars(lesson_id), clampi(stars_earned, 0, 3))


## The first lesson is always open; later ones need a star on the one before.
func is_unlocked(ordered_ids: Array, index: int) -> bool:
	return index == 0 or stars(ordered_ids[index - 1]) >= 1


## Extra credit: levels in a node solved first time with typed numbers (best kept).
func record_calculated(node_id: String, count: int) -> void:
	_calculated[node_id] = maxi(calculated(node_id), count)


func calculated(node_id: String) -> int:
	return _calculated.get(node_id, 0)


## True once every lesson has at least one star (unlocks the kitten skin).
func all_complete(ordered_ids: Array) -> bool:
	for id in ordered_ids:
		if stars(id) < 1:
			return false
	return true


func _back_up_corrupt() -> void:
	var bak := _path + ".bak"
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
	DirAccess.rename_absolute(_path, bak)
	push_warning("ProgressStore: corrupt save moved to %s" % bak)
