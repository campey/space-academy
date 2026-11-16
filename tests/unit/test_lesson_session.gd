extends GutTest

func _lesson() -> Dictionary:
	var lv := func(id: String, phase: String) -> Dictionary: return {"id": id, "phase": phase}
	return {
		"id": "t", "card": {"title": "T", "body": "B", "term": "x"},
		"levels": [lv.call("a", "play"), lv.call("b", "play"), lv.call("c", "apply"),
			lv.call("d", "apply"), lv.call("e", "repack")],
	}

func test_wave_order_is_play_card_apply_repack() -> void:
	var s := LessonSession.new(_lesson())
	var kinds: Array = []
	while not s.finished:
		var cur := s.current()
		kinds.append(cur.kind + ":" + str(cur.get("id", "")))
		if cur.kind == "card":
			s.acknowledge_card()
		else:
			s.submit_level(true, 3)
	assert_eq(kinds, ["level:a", "level:b", "card:", "level:c", "level:d", "level:e"])

func test_failed_level_does_not_advance() -> void:
	var s := LessonSession.new(_lesson())
	s.submit_level(false, 0)
	assert_eq(s.current().id, "a")
	s.submit_level(true, 2)
	assert_eq(s.current().id, "b")

func test_lesson_stars_is_floor_of_average_at_least_one() -> void:
	var s := LessonSession.new(_lesson())
	var stars := [3, 3, 2, 2, 1]
	for st in stars:
		if s.current().kind == "card":
			s.acknowledge_card()
		s.submit_level(true, st)
	assert_true(s.finished)
	assert_eq(s.lesson_stars(), 2)

func test_unfinished_lesson_has_zero_stars() -> void:
	var s := LessonSession.new(_lesson())
	s.submit_level(true, 3)
	assert_eq(s.lesson_stars(), 0)
