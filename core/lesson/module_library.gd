class_name ModuleLibrary
extends RefCounted
## Loads a module's path from module.json: authored lessons in order, with
## practice, review and final-challenge nodes between them.

const KINDS := ["lesson", "practice", "review", "final"]


## Returns { title, nodes: Array[Dictionary], errors: Array[String] }.
## A node is { id, kind, title, blurb, order, skills, count, lesson }.
static func load_module(dir_path: String, lessons: Array) -> Dictionary:
	var errors: Array = []
	var nodes: Array = []
	var json := JSON.new()
	var path := dir_path + "/module.json"
	if not FileAccess.file_exists(path) or json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"title": "", "nodes": nodes, "errors": ["cannot read %s" % path]}
	var data: Dictionary = json.data
	var by_id := {}
	for l in lessons:
		by_id[l.id] = l
	var seen := {}
	for raw in data.get("nodes", []):
		var id := str(raw.get("id", "?"))
		var kind := str(raw.get("kind", ""))
		if seen.has(id):
			errors.append("duplicate node id '%s'" % id)
		seen[id] = true
		if not kind in KINDS:
			errors.append("%s: unknown kind '%s'" % [id, kind])
			continue
		if kind == "lesson":
			if not by_id.has(id):
				errors.append("module lists lesson '%s' but no such lesson exists" % id)
				continue
			var l: Dictionary = by_id[id]
			nodes.append({"id": id, "kind": kind, "title": l.title, "blurb": l.concept, "order": int(l.order),
				"skills": [l.skill], "count": 0, "lesson": l})
			continue
		for key in ["title", "blurb"]:
			if not raw.has(key):
				errors.append("%s: missing '%s'" % [id, key])
		var skills: Array = raw.get("skills", [])
		if kind != "review":
			if skills.is_empty():
				errors.append("%s: needs a list of skills" % id)
			for s in skills:
				if not LevelTemplates.has_template(str(s)):
					errors.append("%s: no level template for skill '%s'" % [id, s])
		nodes.append({"id": id, "kind": kind, "title": str(raw.get("title", id)), "blurb": str(raw.get("blurb", "")),
			"order": 0, "skills": skills, "count": int(raw.get("count", 3)), "lesson": null})
	return {"title": str(data.get("title", "")), "nodes": nodes, "errors": errors}
