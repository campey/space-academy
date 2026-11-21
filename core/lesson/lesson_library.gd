class_name LessonLibrary
extends RefCounted
## Loads lesson JSON files and rejects malformed ones loudly.

const PHASE_ORDER := ["play", "apply", "repack"]
const PREVIEWS := ["full", "fading", "off"]
const CONTROLS := ["slingshot", "burn", "slingshot_burn"]


## Returns { lessons: Array[Dictionary] (sorted, defaults applied), errors: Array[String] }.
static func load_all(dir_path: String) -> Dictionary:
	var lessons: Array = []
	var errors: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return {"lessons": lessons, "errors": ["cannot open %s" % dir_path]}
	var files: Array = []
	for f in dir.get_files():
		if f.begins_with("lesson_") and f.ends_with(".json"):
			files.append(f)
	files.sort()
	for f in files:
		var path := "%s/%s" % [dir_path, f]
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
			errors.append("%s: not valid JSON object" % f)
			continue
		var errs := validate(json.data)
		for e in errs:
			errors.append("%s: %s" % [f, e])
		if errs.is_empty():
			lessons.append(_with_level_defaults(json.data))
	lessons.sort_custom(func(a, b): return a.order < b.order)
	return {"lessons": lessons, "errors": errors}


## `require_card` is false for generated lessons, which have no naming card.
static func validate(lesson: Dictionary, require_card: bool = true) -> Array:
	var errs: Array = []
	var keys := ["id", "order", "title", "skill", "intro", "recap", "levels"]
	if require_card:
		keys.append("card")
	for key in keys:
		if not lesson.has(key):
			errs.append("lesson missing '%s'" % key)
	if not errs.is_empty():
		return errs
	if lesson.has("card"):
		if typeof(lesson.card) != TYPE_DICTIONARY:
			return ["card must be an object"]
		for key in ["term", "title", "body"]:
			if not lesson.card.has(key):
				errs.append("card missing '%s'" % key)
	if typeof(lesson.intro) != TYPE_DICTIONARY or not (lesson.intro.has("title") and lesson.intro.has("body")):
		errs.append("intro needs a title and a body")
	if typeof(lesson.recap) != TYPE_DICTIONARY or not lesson.recap.has("title") or typeof(lesson.recap.get("points")) != TYPE_ARRAY or lesson.recap.points.is_empty():
		errs.append("recap needs a title and a non-empty list of points")
	else:
		for pt in lesson.recap.points:
			if typeof(pt) != TYPE_STRING:
				errs.append("recap points must be text")
				break
	if typeof(lesson.levels) != TYPE_ARRAY or lesson.levels.is_empty():
		errs.append("levels must be a non-empty array")
		return errs
	var seen := {}
	var last_phase := -1
	for lv in lesson.levels:
		var id := str(lv.get("id", "?"))
		if seen.has(id):
			errs.append("duplicate level id '%s'" % id)
		seen[id] = true
		var phase_idx: int = PHASE_ORDER.find(lv.get("phase", ""))
		if phase_idx == -1:
			errs.append("%s: unknown phase" % id)
		elif phase_idx < last_phase:
			errs.append("%s: phases must run play, apply, repack" % id)
		else:
			last_phase = phase_idx
		errs.append_array(validate_level(lv))
	return errs


## Problems with one level (authored or generated); empty if it is fine.
static func validate_level(lv: Dictionary) -> Array:
	var id := str(lv.get("id", "?"))
	var errs: Array = []
	for key in ["id", "phase", "control", "prompt", "goals", "reference"]:
		if not lv.has(key):
			errs.append("%s: missing '%s'" % [id, key])
	if not errs.is_empty():
		return errs
	if not lv.control in CONTROLS:
		errs.append("%s: unknown control '%s'" % [id, lv.control])
		return errs
	if lv.has("story"):
		var story = lv.story
		if typeof(story) != TYPE_DICTIONARY or typeof(story.get("text")) != TYPE_STRING or story.text.strip_edges() == "":
			errs.append("%s: story needs some text" % id)
		elif story.has("marker") and story.marker != "" and not MarkerArt.is_known(story.marker):
			errs.append("%s: unknown story marker '%s'" % [id, story.marker])
	if lv.has("preview") and not lv.preview in PREVIEWS:
		errs.append("%s: unknown preview '%s'" % [id, lv.preview])
	if typeof(lv.goals) != TYPE_ARRAY or lv.goals.is_empty():
		errs.append("%s: goals must be a non-empty array" % id)
	else:
		for g in lv.goals:
			errs.append_array(_validate_goal(g, id))
	if lv.control == "slingshot":
		errs.append_array(_validate_launch(lv, id))
	elif lv.control == "slingshot_burn":
		errs.append_array(_validate_launch(lv, id))
		errs.append_array(_validate_burns(lv, id, false))
	else:
		errs.append_array(_validate_burns(lv, id, true))
	return errs


static func _validate_launch(lv: Dictionary, id: String) -> Array:
	var errs: Array = []
	if not (lv.reference.has("prograde") and lv.reference.has("radial")):
		errs.append("%s: reference needs prograde and radial" % id)
	else:
		var max_speed: float = lv.get("max_speed", LevelSim.LEVEL_DEFAULTS.max_speed)
		if Vector2(lv.reference.prograde, lv.reference.radial).length() > max_speed:
			errs.append("%s: reference speed exceeds max_speed" % id)
	return errs


static func _validate_burns(lv: Dictionary, id: String, needs_start: bool) -> Array:
	var errs: Array = []
	if not lv.has("burn_accel") or (needs_start and not lv.has("start")):
		errs.append("%s: burn level needs %s" % [id, "start and burn_accel" if needs_start else "burn_accel"])
	if not lv.reference.has("plan") or typeof(lv.reference.plan) != TYPE_ARRAY or lv.reference.plan.is_empty():
		errs.append("%s: burn reference needs a plan" % id)
	else:
		for b in lv.reference.plan:
			for key in ["dir", "start", "duration"]:
				if not b.has(key):
					errs.append("%s: burn plan entry missing '%s'" % [id, key])
	return errs


static func _validate_goal(g, id: String) -> Array:
	if typeof(g) != TYPE_DICTIONARY or not g.has("type"):
		return ["%s: goal must be an object with a type" % id]
	if not GoalEvaluator.is_known_type(g.type):
		return ["%s: unknown goal type '%s'" % [id, g.type]]
	var errs: Array = []
	for field in GoalEvaluator.FIELDS[g.type]:
		if not g.has(field):
			errs.append("%s: goal '%s' missing '%s'" % [id, g.type, field])
	return errs


static func _with_level_defaults(lesson: Dictionary) -> Dictionary:
	var l := lesson.duplicate(true)
	var levels: Array = []
	for lv in l.levels:
		levels.append(LevelSim.with_defaults(lv))
	l.levels = levels
	return l
