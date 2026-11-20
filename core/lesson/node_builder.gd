class_name NodeBuilder
extends RefCounted
## Turns a module node into a lesson the player can run. Lessons are authored data;
## practice, review and the final challenge are generated from level templates when
## the player opens them, so they differ every time.

const LEVELS := 5


static func build(node: Dictionary, memory: ConceptMemory, now: float, seed_value: int) -> Dictionary:
	if node.kind == "lesson":
		return node.lesson
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [node.id, seed_value])
	var skills := _pick_skills(node, memory, now, rng)
	var hard: bool = node.kind == "final"
	var levels: Array = []
	for i in LEVELS:
		var lv := LevelTemplates.make(skills[i], seed_value * 100 + i, hard)
		if node.kind == "practice" and i == LEVELS - 1:
			lv["phase"] = "repack"
		levels.append(lv)
	var distinct := _distinct(skills)
	var names: Array = distinct.map(func(s): return SkillInfo.skill_name(s))
	var points: Array = distinct.map(func(s): return SkillInfo.reminder(s))
	return {
		"id": node.id,
		"order": 0,
		"title": node.title,
		"concept": node.blurb,
		"skill": "mixed",
		"intro": {"title": _intro_title(node), "body": _intro_body(node, names)},
		"recap": {"title": "What we practised", "points": points},
		"levels": levels,
	}


## Which skill each of the lesson's levels exercises.
static func _pick_skills(node: Dictionary, memory: ConceptMemory, now: float, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	match node.kind:
		"review":
			var weakest := memory.weakest(LevelTemplates.SKILLS, int(node.get("count", 3)), now)
			for i in LEVELS:
				out.append(weakest[i % weakest.size()])
		"final":
			var pool := _shuffled(LevelTemplates.SKILLS, rng)
			for i in LEVELS:
				out.append(pool[i % pool.size()])
		_:
			var pool := _shuffled(node.skills, rng)
			for i in LEVELS:
				out.append(pool[i % pool.size()])
	return out


static func _shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
	var a := items.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a


static func _distinct(items: Array) -> Array:
	var out: Array = []
	for x in items:
		if not x in out:
			out.append(x)
	return out


static func _intro_title(node: Dictionary) -> String:
	match node.kind:
		"review":
			return "A quick refresher"
		"final":
			return "Mission: put it all together"
	return "Mixed missions"


static func _intro_body(node: Dictionary, names: Array) -> String:
	var list := ", ".join(names)
	match node.kind:
		"review":
			return "These are the skills that have faded most: %s. Fresh missions, no new ideas." % list
		"final":
			return "Every skill at once, with no guide and tighter targets. Show what you have learned."
	return "More missions on %s, with new numbers each time. No new ideas, just practice." % list
