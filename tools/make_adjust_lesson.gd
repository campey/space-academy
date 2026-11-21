extends SceneTree
## Dev tool: writes lessons/unit1/lesson_08.json (adjust after launch) from the level
## templates, so its levels are checked by the same code as generated ones.
##   godot --headless -s tools/make_adjust_lesson.gd


func _is_transfer(lv: Dictionary) -> bool:
	for g in lv.goals:
		if g.type == "eccentricity_below":
			return true
	return false


## The first seed (from `from`) whose adjust level is the wanted flavour.
func _find(transfer: bool, hard: bool, from: int) -> Dictionary:
	for s in range(from, from + 300):
		var lv := LevelTemplates.make("adjust", s, hard)
		if not lv.is_empty() and _is_transfer(lv) == transfer:
			return lv
	return {}


func _tidy(lv: Dictionary, id: String, phase: String, preview: String) -> Dictionary:
	var out := lv.duplicate(true)
	out["id"] = id
	out["phase"] = phase
	out["preview"] = preview
	for key in ["planet", "stars", "markers", "hint"]:
		out.erase(key)
	return out


func _initialize() -> void:
	var a := _tidy(_find(false, false, 10), "u1l8a", "play", "full")
	a["goals"] = [{"type": "any"}]
	a["prompt"] = "Launch, then hold a burn button and watch your orbit change."
	a["story"] = {"text": "Practice run on the platform. Launch, then fire a short burn and see what it does to your orbit."}
	a["hint"] = "Let go of a burn button to check your orbit."

	var b := _tidy(_find(false, false, 40), "u1l8b", "play", "full")
	var target: float = (b.goals[1].min + b.goals[1].max) * 0.5
	b["goals"][1] = {"type": "apoapsis_alt_between", "min": target - 10000.0, "max": target + 10000.0}
	b["prompt"] = "Launch, then burn to put your high point within 10 km of %d km." % roundi(target / 1000.0)
	b["story"] = {"text": "Burrow-1 holds a loose orbit at %d km. Launch, then burn to match its height." % roundi(target / 1000.0), "marker": "station"}

	var c := _tidy(_find(false, false, 80), "u1l8c", "apply", "fading")
	var d := _tidy(_find(true, false, 20), "u1l8d", "apply", "fading")
	d["hint"] = "Use time warp to reach the high point, then burn prograde."
	var e := _tidy(_find(false, true, 120), "u1l8e", "repack", "off")

	var lesson := {
		"id": "u1l8", "order": 8, "title": "Adjust after launch",
		"concept": "A launch gets you close; a burn finishes the job", "skill": "adjust",
		"intro": {"title": "Mission: launch, then adjust",
			"body": "The slingshot is quick but rough. This time you launch first, then use your burn buttons to fine-tune the orbit onto a tight target. Let go of a burn button to check your orbit."},
		"card": {"term": "Trim burn", "title": "Launch, then trim", "visual": "adjust",
			"body": "Each pixel of pull changes your launch speed by about 36 km/h, too coarse for a tight target. A short burn right after launch changes your speed in tiny steps, so you can trim your orbit onto the target."},
		"recap": {"title": "Launch, then adjust", "points": [
			"A slingshot launch is quick but coarse: about 36 km/h for every pixel of pull.",
			"A short burn after launch trims your speed in tiny steps, so the orbit lands on the target.",
			"To reach a round orbit at a new height, launch up to that height, then burn prograde at the high point."]},
		"levels": [a, b, c, d, e],
	}
	var f := FileAccess.open("res://lessons/unit1/lesson_08.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(lesson, "  ") + "\n")
	f.close()
	var problems := LessonLibrary.validate(lesson)
	print("lesson 8 written; validation problems: ", problems)
	for lv in lesson.levels:
		var full := LevelSim.with_defaults(lv)
		print(lv.id, " ", lv.phase, " ", lv.preview, " reference passes: ", GoalEvaluator.check(full.goals, LevelSim.evaluate_reference(full)), " | ", lv.story.text)
	quit()
