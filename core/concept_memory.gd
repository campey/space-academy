class_name ConceptMemory
extends RefCounted
## How well the player still remembers each skill, with the shape of Duolingo's
## "half-life" model: every skill has a half-life in days, the chance you still
## remember it is 2^(-days since practice / half-life), a success doubles the
## half-life and a miss halves it. Review picks the skills with the lowest recall.

const START_HALF_LIFE_DAYS := 1.0
const MIN_HALF_LIFE_DAYS := 0.25
const MAX_HALF_LIFE_DAYS := 120.0
const SECONDS_PER_DAY := 86400.0

var _items := {}  # skill -> { half_life, last, attempts, correct }


func has_skill(skill: String) -> bool:
	return _items.has(skill)


## Note one attempt at a skill. `now` is a unix time in seconds.
func record(skill: String, success: bool, now: float) -> void:
	var it: Dictionary = _items.get(skill, {"half_life": START_HALF_LIFE_DAYS, "last": now, "attempts": 0, "correct": 0})
	var h: float = it.half_life
	h = h * 2.0 if success else h * 0.5
	it.half_life = clampf(h, MIN_HALF_LIFE_DAYS, MAX_HALF_LIFE_DAYS)
	it.last = now
	it.attempts += 1
	if success:
		it.correct += 1
	_items[skill] = it


func half_life_days(skill: String) -> float:
	return _items[skill].half_life if _items.has(skill) else START_HALF_LIFE_DAYS


func attempts(skill: String) -> int:
	return _items[skill].attempts if _items.has(skill) else 0


func correct(skill: String) -> int:
	return _items[skill].correct if _items.has(skill) else 0


## Estimated chance (0..1) the player still remembers the skill; 0 if never seen.
func recall(skill: String, now: float) -> float:
	if not _items.has(skill):
		return 0.0
	var it: Dictionary = _items[skill]
	var days := maxf(now - float(it.last), 0.0) / SECONDS_PER_DAY
	return pow(2.0, -days / float(it.half_life))


## The `count` skills from `skills` with the lowest recall, weakest first.
func weakest(skills: Array, count: int, now: float) -> Array:
	var ranked := skills.duplicate()
	ranked.sort_custom(func(a, b):
		var ra := recall(a, now)
		var rb := recall(b, now)
		if is_equal_approx(ra, rb):
			return skills.find(a) < skills.find(b)
		return ra < rb)
	return ranked.slice(0, count)


func to_dict() -> Dictionary:
	return _items.duplicate(true)


## Load saved data, skipping anything malformed.
func from_dict(d: Dictionary) -> void:
	_items = {}
	for skill in d:
		var it = d[skill]
		if typeof(it) != TYPE_DICTIONARY:
			continue
		if not (it.has("half_life") and it.has("last") and it.has("attempts") and it.has("correct")):
			continue
		var all_numbers := true
		for key in ["half_life", "last", "attempts", "correct"]:
			if typeof(it[key]) != TYPE_FLOAT and typeof(it[key]) != TYPE_INT:
				all_numbers = false
		if not all_numbers:
			continue
		_items[str(skill)] = {
			"half_life": clampf(float(it.half_life), MIN_HALF_LIFE_DAYS, MAX_HALF_LIFE_DAYS),
			"last": float(it.last),
			"attempts": int(it.attempts),
			"correct": int(it.correct),
		}
