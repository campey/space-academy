class_name LessonSession
extends RefCounted
## Walks one lesson through its semantic wave:
## mission briefing -> play levels -> naming card -> apply levels -> repack level
## -> recap. The briefing and recap are optional in the data.

var finished := false
var _steps: Array = []
var _index := 0
var _stars: Array[int] = []


func _init(lesson: Dictionary) -> void:
	var plays: Array = []
	var rest: Array = []
	for lv in lesson.levels:
		if lv.phase == "play":
			plays.append({"kind": "level"}.merged(lv))
		else:
			rest.append({"kind": "level"}.merged(lv))
	if lesson.has("intro"):
		_steps.append({"kind": "intro", "intro": lesson.intro})
	_steps.append_array(plays)
	if lesson.has("card"):
		_steps.append({"kind": "card", "card": lesson.card})
	_steps.append_array(rest)
	if lesson.has("recap"):
		_steps.append({"kind": "recap", "recap": lesson.recap})


func current() -> Dictionary:
	return _steps[_index]


func submit_level(passed: bool, stars_earned: int) -> void:
	if finished or current().kind != "level" or not passed:
		return
	_stars.append(clampi(stars_earned, 1, 3))
	_advance()


## Move past a briefing, naming card or recap.
func acknowledge_card() -> void:
	if not finished and current().kind != "level":
		_advance()


func step_count() -> int:
	return _steps.size()


## Floor of the average level stars, at least 1 once finished; 0 before then.
func lesson_stars() -> int:
	if not finished or _stars.is_empty():
		return 0
	var total := 0
	for s in _stars:
		total += s
	return maxi(1, total / _stars.size())


func _advance() -> void:
	_index += 1
	if _index >= _steps.size():
		_index = _steps.size() - 1
		finished = true
