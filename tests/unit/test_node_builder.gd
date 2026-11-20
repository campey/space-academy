extends GutTest

const DAY := 86400.0

func _practice() -> Dictionary:
	return {"id": "p1", "kind": "practice", "title": "Practice 1", "blurb": "Mixed missions.", "skills": ["gravity", "apoapsis", "orbit"]}

func _review() -> Dictionary:
	return {"id": "r1", "kind": "review", "title": "Review", "blurb": "Refresher.", "count": 3}

func _final() -> Dictionary:
	return {"id": "f1", "kind": "final", "title": "Final challenge", "blurb": "Everything.", "skills": LevelTemplates.SKILLS}

func _solvable(lv: Dictionary) -> bool:
	return GoalEvaluator.check(lv.goals, LevelSim.evaluate_reference(lv))

func test_a_practice_node_makes_five_solvable_levels_covering_its_skills() -> void:
	var lesson := NodeBuilder.build(_practice(), ConceptMemory.new(), 0.0, 11)
	assert_eq(lesson.levels.size(), 5)
	var seen := {}
	for lv in lesson.levels:
		assert_true(_solvable(lv), lv.id)
		seen[lv.skill] = true
	for s in ["gravity", "apoapsis", "orbit"]:
		assert_true(seen.has(s), "%s is practised" % s)
	assert_false(seen.has("escape"), "only the node's own skills")

func test_a_generated_lesson_passes_validation_without_a_naming_card() -> void:
	for node in [_practice(), _review(), _final()]:
		var lesson := NodeBuilder.build(node, ConceptMemory.new(), 0.0, 5)
		assert_eq(LessonLibrary.validate(lesson, false), [], node.kind)
		assert_false(lesson.has("card"))
		assert_eq(lesson.id, node.id)

func test_level_ids_are_unique_within_a_lesson() -> void:
	for seed_value in 10:
		var lesson := NodeBuilder.build(_practice(), ConceptMemory.new(), 0.0, seed_value)
		var ids := {}
		for lv in lesson.levels:
			assert_false(ids.has(lv.id), "duplicate %s" % lv.id)
			ids[lv.id] = true

func test_review_targets_the_weakest_skills() -> void:
	var memory := ConceptMemory.new()
	memory.record("gravity", true, 0.0)
	memory.record("apoapsis", true, 0.0)
	memory.record("orbit", true, 0.0)
	# Escape, ellipse, burns have never been seen, so they are the weakest.
	var lesson := NodeBuilder.build(_review(), memory, DAY, 4)
	var skills := {}
	for lv in lesson.levels:
		skills[lv.skill] = true
	assert_true(skills.has("escape") and skills.has("ellipse") and skills.has("burns"), "the unseen skills come first")
	assert_false(skills.has("gravity"))

func test_review_with_a_fresh_player_still_builds_a_lesson() -> void:
	var lesson := NodeBuilder.build(_review(), ConceptMemory.new(), 0.0, 1)
	assert_eq(lesson.levels.size(), 5)

func test_the_final_challenge_is_all_hard() -> void:
	var lesson := NodeBuilder.build(_final(), ConceptMemory.new(), 0.0, 9)
	for lv in lesson.levels:
		assert_eq(lv.preview, "off")
		assert_eq(lv.phase, "repack")
		assert_true(_solvable(lv))

func test_different_seeds_give_different_missions() -> void:
	var a := NodeBuilder.build(_practice(), ConceptMemory.new(), 0.0, 1)
	var b := NodeBuilder.build(_practice(), ConceptMemory.new(), 0.0, 2)
	assert_ne(a.levels[0].story.text + a.levels[1].story.text, b.levels[0].story.text + b.levels[1].story.text)

func test_the_recap_has_one_reminder_per_skill_practised() -> void:
	var lesson := NodeBuilder.build(_practice(), ConceptMemory.new(), 0.0, 3)
	assert_eq(lesson.recap.points.size(), 3)
	for pt in lesson.recap.points:
		assert_gt(pt.length(), 20)

func test_a_static_lesson_node_returns_its_lesson_untouched() -> void:
	var lesson := {"id": "x", "levels": [], "title": "T"}
	var out := NodeBuilder.build({"id": "x", "kind": "lesson", "lesson": lesson}, ConceptMemory.new(), 0.0, 1)
	assert_eq(out, lesson)

func test_a_generated_lesson_plays_through_the_session() -> void:
	var lesson := NodeBuilder.build(_practice(), ConceptMemory.new(), 0.0, 2)
	var s := LessonSession.new(lesson)
	var kinds: Array = []
	while not s.finished:
		var cur := s.current()
		kinds.append(cur.kind)
		if cur.kind == "level":
			s.submit_level(true, 3)
		else:
			s.acknowledge_card()
	assert_eq(kinds, ["intro", "level", "level", "level", "level", "level", "recap"])
	assert_eq(s.lesson_stars(), 3)
