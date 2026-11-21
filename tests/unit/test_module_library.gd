extends GutTest

func _lessons() -> Array:
	return LessonLibrary.load_all("res://lessons/unit1").lessons

func test_unit1_module_loads_without_errors() -> void:
	var m := ModuleLibrary.load_module("res://lessons/unit1", _lessons())
	assert_eq(m.errors, [])
	assert_eq(m.title, "Orbital basics")

func test_the_path_is_lessons_then_practice_then_review_then_a_final() -> void:
	var m := ModuleLibrary.load_module("res://lessons/unit1", _lessons())
	var kinds: Array = []
	for n in m.nodes:
		kinds.append(n.kind)
	assert_eq(kinds, ["lesson", "lesson", "lesson", "practice", "lesson", "lesson", "practice", "lesson", "lesson", "lesson", "review", "final"])

func test_every_lesson_appears_once_in_order() -> void:
	var m := ModuleLibrary.load_module("res://lessons/unit1", _lessons())
	var ids: Array = []
	for n in m.nodes:
		if n.kind == "lesson":
			ids.append(n.id)
	assert_eq(ids, ["u1l1", "u1l2", "u1l3", "u1l4", "u1l5", "u1l6", "u1l7", "u1l8"])

func test_node_ids_are_unique() -> void:
	var m := ModuleLibrary.load_module("res://lessons/unit1", _lessons())
	var seen := {}
	for n in m.nodes:
		assert_false(seen.has(n.id), n.id)
		seen[n.id] = true

func test_practice_only_uses_skills_that_have_templates() -> void:
	var m := ModuleLibrary.load_module("res://lessons/unit1", _lessons())
	for n in m.nodes:
		if n.kind in ["practice", "final"]:
			for s in n.skills:
				assert_true(LevelTemplates.has_template(s), "%s uses %s" % [n.id, s])

func test_a_practice_node_only_covers_what_has_been_taught_before_it() -> void:
	var m := ModuleLibrary.load_module("res://lessons/unit1", _lessons())
	var taught := {}
	for n in m.nodes:
		if n.kind == "lesson":
			taught[n.lesson.skill] = true
		elif n.kind == "practice":
			for s in n.skills:
				assert_true(taught.has(s), "%s practises %s before it is taught" % [n.id, s])

func test_an_unknown_lesson_or_kind_is_reported() -> void:
	var dir := "user://test_module"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/module.json", FileAccess.WRITE)
	f.store_string('{"title":"T","nodes":[{"kind":"lesson","id":"nope"},{"kind":"banana","id":"b"}]}')
	f.close()
	var m := ModuleLibrary.load_module(dir, _lessons())
	assert_gte(m.errors.size(), 2)

func test_every_node_has_a_title_and_blurb() -> void:
	var m := ModuleLibrary.load_module("res://lessons/unit1", _lessons())
	for n in m.nodes:
		assert_gt(n.title.length(), 2, n.id)
		assert_gt(n.blurb.length(), 10, n.id)
