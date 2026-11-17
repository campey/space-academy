extends GutTest
## Drives the real app scenes headlessly, the way a player would.

const SAVE := "user://test_flow.json"


func before_each() -> void:
	for p in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _main() -> Node:
	var m: Node = load("res://app/main.tscn").instantiate()
	m.store_path = SAVE
	m.size = Vector2(1080, 1920)
	add_child_autofree(m)
	return m


func _lesson_buttons(m: Node) -> Array:
	var out: Array = []
	for b in m.find_children("*", "Button", true, false):
		if b.custom_minimum_size.y == 150.0:
			out.append(b)
	return out


const CARD_PROMPTS := ["Mission briefing", "New word", "What we learned"]


## Play every level of lesson `index` with its reference solution, the way a
## player would: press whatever the main button offers. Returns the card
## screens seen, in order.
func _play_lesson_with_reference(m: Node, index: int) -> Array:
	m.open_lesson(index)
	var p: LessonPlayer = m.current_player()
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	var cards: Array = []
	var guard := 0
	while not p.is_summary() and guard < 50:
		guard += 1
		var btn := p.primary_button()
		if btn.visible and p.prompt_text() in CARD_PROMPTS:
			cards.append(p.prompt_text())
			btn.pressed.emit()
		elif btn.visible:
			btn.pressed.emit()  # Continue
		else:
			var game := p.current_game()
			game.apply_reference()
			game._process(10.0)  # let the flight animation finish
			assert_true(btn.visible, "level should be graded")
		await get_tree().process_frame
	assert_true(p.is_summary(), "lesson reaches its summary")
	p.primary_button().pressed.emit()
	return cards


## Press past the mission briefing so the first level is showing.
func _start_first_level(p: LessonPlayer) -> void:
	assert_eq(p.prompt_text(), "Mission briefing")
	p.primary_button().pressed.emit()


func test_map_shows_seven_lessons_first_unlocked_rest_locked() -> void:
	var m := _main()
	await get_tree().process_frame
	assert_eq(m.errors, [])
	var buttons := _lesson_buttons(m)
	assert_eq(buttons.size(), 7)
	assert_false(buttons[0].disabled)
	for i in range(1, 7):
		assert_true(buttons[i].disabled, "lesson %d starts locked" % (i + 1))


func test_every_lesson_can_be_completed_with_reference_solutions() -> void:
	var m := _main()
	await get_tree().process_frame
	for i in 7:
		var cards: Array = await _play_lesson_with_reference(m, i)
		assert_eq(cards, ["Mission briefing", "New word", "What we learned"], "lesson %d cards, in order" % (i + 1))
		assert_eq(m.store.stars(m.lessons[i].id), 3, "lesson %d earns 3 stars" % (i + 1))
		assert_null(m.current_player(), "back on the map")
	for b in _lesson_buttons(m):
		assert_false(b.disabled)


func test_completing_a_lesson_unlocks_the_next() -> void:
	var m := _main()
	await get_tree().process_frame
	await _play_lesson_with_reference(m, 0)
	await get_tree().process_frame
	var buttons := _lesson_buttons(m)
	assert_false(buttons[1].disabled)
	assert_true(buttons[2].disabled)


func test_progress_survives_a_restart() -> void:
	var m := _main()
	await get_tree().process_frame
	await _play_lesson_with_reference(m, 0)
	var m2 := _main()
	await get_tree().process_frame
	assert_eq(m2.store.stars(m2.lessons[0].id), 3)


func test_failed_attempt_explains_and_retry_costs_a_star() -> void:
	var m := _main()
	await get_tree().process_frame
	m.store.record(m.lessons[0].id, 1)  # unlock lesson 2
	m.open_lesson(1)
	var p: LessonPlayer = m.current_player()
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	_start_first_level(p)
	# Level 1 of lesson 2 is "any": pass it with the reference.
	p.current_game().apply_reference()
	p.current_game()._process(10.0)
	p.primary_button().pressed.emit()
	await get_tree().process_frame
	# Level 2 needs apoapsis >= 40 km. Throw too weakly first.
	var game: SlingshotGame = p.current_game()
	game.launch(Vector2(0, -300.0))
	game._process(10.0)
	assert_string_contains(p.status_text(), "highest point")
	assert_eq(p.primary_button().text, "Try again")
	p.primary_button().pressed.emit()
	game.apply_reference()
	game._process(10.0)
	assert_string_contains(p.status_text(), "2 star", "second attempt earns two stars")


func test_pull_maps_to_launch_velocity() -> void:
	var lv := LevelSim.with_defaults({"id": "x", "phase": "play", "control": "slingshot", "prompt": "p",
		"goals": [{"type": "any"}], "reference": {"prograde": 0.0, "radial": 0.0}, "max_speed": 2000.0})
	var g := SlingshotGame.new()
	g.setup(lv, "meerkat")
	var v := g.pull_to_velocity(Vector2(-SlingshotGame.MAX_PULL_PX, 0))
	assert_almost_eq(v.x, 2000.0, 0.01)
	assert_eq(g.pull_to_velocity(Vector2(0, 5000.0)).length(), 2000.0, "pull is capped")
	g.free()


func test_kitten_skin_unlocks_after_finishing_everything() -> void:
	var m := _main()
	await get_tree().process_frame
	for lesson in m.lessons:
		m.store.record(lesson.id, 1)
	m.show_map()
	await get_tree().process_frame
	var found := false
	for b in m.find_children("*", "Button", true, false):
		if b.text.begins_with("Skin:"):
			found = true
			b.pressed.emit()
	assert_true(found, "skin button visible once all lessons are complete")
	assert_eq(m.store.skin, "kitten")


func test_screens_fill_the_window() -> void:
	var m := _main()
	await get_tree().process_frame
	await get_tree().process_frame
	var buttons := _lesson_buttons(m)
	assert_gt(buttons[0].size.x, m.size.x * 0.9, "lesson rows span the screen width")
	m.open_lesson(0)
	await get_tree().process_frame
	await get_tree().process_frame
	var p: LessonPlayer = m.current_player()
	assert_eq(p.size, m.size, "player fills the app")
	_start_first_level(p)
	await get_tree().process_frame
	var g := p.current_game()
	assert_gt(g.size.x, m.size.x * 0.9, "mini-game area is wide")
	assert_gt(g.size.y, m.size.y * 0.3, "mini-game area is tall")


func test_the_recap_comes_after_the_last_level_and_before_the_stars() -> void:
	var m := _main()
	await get_tree().process_frame
	m.open_lesson(0)
	var p: LessonPlayer = m.current_player()
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	var guard := 0
	while is_instance_valid(p) and not p.is_summary() and p.prompt_text() != "What we learned" and guard < 50:
		guard += 1
		var btn := p.primary_button()
		if btn.visible:
			btn.pressed.emit()
		else:
			p.current_game().apply_reference()
			p.current_game()._process(10.0)
		await get_tree().process_frame
	assert_true(is_instance_valid(p) and not p.is_summary(), "the recap screen is reached before the summary")
	assert_eq(p.prompt_text(), "What we learned")
	assert_eq(p.primary_button().text, "Finish")
	p.primary_button().pressed.emit()
	assert_true(p.is_summary())
	assert_eq(p.prompt_text(), "Lesson complete!")
