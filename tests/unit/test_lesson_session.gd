extends GutTest

func _lesson() -> Dictionary:
	var lv := func(id: String, phase: String) -> Dictionary: return {"id": id, "phase": phase}
	return {
		"id": "t", "card": {"title": "T", "body": "B", "term": "x"},
		"intro": {"title": "Mission", "body": "Do the thing."},
		"recap": {"title": "Learned", "points": ["one", "two"]},
		"levels": [lv.call("a", "play"), lv.call("b", "play"), lv.call("c", "apply"),
			lv.call("d", "apply"), lv.call("e", "repack")],
	}

func _walk(s: LessonSession) -> Array:
	var kinds: Array = []
	while not s.finished:
		var cur := s.current()
		kinds.append(cur.kind + ":" + str(cur.get("id", "")))
		if cur.kind == "level":
			s.submit_level(true, 3)
		else:
			s.acknowledge_card()
	return kinds

func test_wave_order_is_intro_play_card_apply_repack_recap() -> void:
	assert_eq(_walk(LessonSession.new(_lesson())),
		["intro:", "level:a", "level:b", "card:", "level:c", "level:d", "level:e", "recap:"])

func test_lesson_is_not_finished_until_the_recap_is_acknowledged() -> void:
	var s := LessonSession.new(_lesson())
	s.acknowledge_card()  # intro
	for i in 5:
		if s.current().kind == "card":
			s.acknowledge_card()
		s.submit_level(true, 3)
	assert_false(s.finished, "last level passed, recap still to read")
	assert_eq(s.current().kind, "recap")
	s.acknowledge_card()
	assert_true(s.finished)

func test_a_lesson_without_intro_or_recap_still_works() -> void:
	var l := _lesson()
	l.erase("intro")
	l.erase("recap")
	assert_eq(_walk(LessonSession.new(l)), ["level:a", "level:b", "card:", "level:c", "level:d", "level:e"])

func test_step_count_includes_the_cards() -> void:
	assert_eq(LessonSession.new(_lesson()).step_count(), 8)

func test_failed_level_does_not_advance() -> void:
	var s := LessonSession.new(_lesson())
	s.acknowledge_card()  # intro
	s.submit_level(false, 0)
	assert_eq(s.current().id, "a")
	s.submit_level(true, 2)
	assert_eq(s.current().id, "b")

func test_lesson_stars_is_floor_of_average_at_least_one() -> void:
	var s := LessonSession.new(_lesson())
	var stars := [3, 3, 2, 2, 1]
	for st in stars:
		if s.current().kind != "level":
			s.acknowledge_card()
		s.submit_level(true, st)
	s.acknowledge_card()  # recap
	assert_true(s.finished)
	assert_eq(s.lesson_stars(), 2)

func test_unfinished_lesson_has_zero_stars() -> void:
	var s := LessonSession.new(_lesson())
	s.acknowledge_card()
	s.submit_level(true, 3)
	assert_eq(s.lesson_stars(), 0)

func test_the_naming_card_is_optional() -> void:
	var l := _lesson()
	l.erase("card")
	var kinds: Array = []
	var s := LessonSession.new(l)
	while not s.finished:
		var cur := s.current()
		kinds.append(cur.kind)
		if cur.kind == "level":
			s.submit_level(true, 3)
		else:
			s.acknowledge_card()
	assert_false("card" in kinds)
