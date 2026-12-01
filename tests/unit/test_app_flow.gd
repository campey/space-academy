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


## The lesson stones on the path, in lesson order.
func _lesson_buttons(m: Node) -> Array:
	return m.find_children("*", "StoneButton", true, false)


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
	p.leave_button().pressed.emit()
	await get_tree().process_frame  # the screen switch is deferred
	return cards


## Press past the mission briefing so the first level is showing.
func _start_first_level(p: LessonPlayer) -> void:
	assert_eq(p.prompt_text(), "Mission briefing")
	p.primary_button().pressed.emit()


func test_map_shows_every_node_first_unlocked_rest_locked() -> void:
	var m := _main()
	await get_tree().process_frame
	assert_eq(m.errors, [])
	var buttons := _lesson_buttons(m)
	assert_eq(buttons.size(), 12, "8 lessons, 2 practice, a review and a final")
	assert_false(buttons[0].disabled)
	for i in range(1, 12):
		assert_true(buttons[i].disabled, "lesson %d starts locked" % (i + 1))


func test_every_lesson_can_be_completed_with_reference_solutions() -> void:
	var m := _main()
	await get_tree().process_frame
	for i in m.lessons.size():
		var cards: Array = await _play_lesson_with_reference(m, i)
		assert_eq(cards, ["Mission briefing", "New word", "What we learned"], "lesson %d cards, in order" % (i + 1))
		assert_eq(m.store.stars(m.lessons[i].id), 3, "lesson %d earns 3 stars" % (i + 1))
		assert_null(m.current_player(), "back on the map")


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
	for node in m.nodes:
		m.store.record(node.id, 1)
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
	var path: Control = m.find_children("*", "LessonPath", true, false)[0]
	assert_gt(path.size.x, m.size.x * 0.9, "the path spans the screen width")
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


# ---- The galaxy path map and the ways out ------------------------------------

func test_tapping_a_stone_previews_the_lesson_before_starting_it() -> void:
	var m := _main()
	await get_tree().process_frame
	var stones := _lesson_buttons(m)
	stones[0].pressed.emit()
	await get_tree().process_frame
	assert_null(m.current_player(), "a tap only previews")
	var start: Button = null
	for b in m.find_children("*", "Button", true, false):
		if b.text == "Start":
			start = b
	assert_not_null(start, "the preview offers Start")
	start.pressed.emit()
	await get_tree().process_frame  # the screen switch is deferred
	assert_not_null(m.current_player())
	assert_string_contains(m.current_player().title_text(), "Yeet")

func test_locked_stones_cannot_be_opened() -> void:
	var m := _main()
	await get_tree().process_frame
	var stones := _lesson_buttons(m)
	assert_true(stones[3].disabled)
	assert_false(stones[0].disabled)

func test_the_next_lesson_to_do_is_marked() -> void:
	var m := _main()
	await get_tree().process_frame
	assert_eq(m.find_children("*", "LessonPath", true, false)[0].current_index, 0)
	m.store.record(m.lessons[0].id, 2)
	m.show_map()
	await get_tree().process_frame
	assert_eq(m.find_children("*", "LessonPath", true, false)[0].current_index, 1)

func test_android_back_leaves_a_lesson_for_the_map() -> void:
	var m := _main()
	await get_tree().process_frame
	m.open_lesson(0)
	assert_not_null(m.current_player())
	assert_true(m.handle_back(), "back is used up leaving the lesson")
	assert_null(m.current_player())
	assert_false(m.handle_back(), "back on the map is left to quit the app")

func test_finishing_a_lesson_offers_the_next_one() -> void:
	var m := _main()
	await get_tree().process_frame
	m.open_lesson(0)
	var p: LessonPlayer = m.current_player()
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	var guard := 0
	while not p.is_summary() and guard < 60:
		guard += 1
		var btn := p.primary_button()
		if btn.visible:
			btn.pressed.emit()
		else:
			p.current_game().apply_reference()
			p.current_game()._process(10.0)
		await get_tree().process_frame
	assert_eq(p.primary_button().text, "Next lesson")
	assert_eq(p.leave_button().text, "Back to the map")
	p.primary_button().pressed.emit()
	await get_tree().process_frame
	var next: LessonPlayer = m.current_player()
	assert_not_null(next)
	assert_string_contains(next.title_text(), "Higher")
	assert_eq(m.store.stars(m.lessons[0].id), 3, "the first lesson was saved on the way")

func test_the_last_node_only_offers_the_map() -> void:
	var m := _main()
	await get_tree().process_frame
	m.open_node(m.nodes.size() - 1)
	var p: LessonPlayer = m.current_player()
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	var guard := 0
	while not p.is_summary() and guard < 60:
		guard += 1
		var btn := p.primary_button()
		if btn.visible:
			btn.pressed.emit()
		else:
			p.current_game().apply_reference()
			p.current_game()._process(10.0)
		await get_tree().process_frame
	assert_eq(p.primary_button().text, "Back to the map")
	assert_eq(p.leave_button(), p.primary_button())

# ---- Story and memory ---------------------------------------------------------

func test_the_mission_story_is_shown_with_the_level() -> void:
	var m := _main()
	await get_tree().process_frame
	m.open_lesson(0)
	var p: LessonPlayer = m.current_player()
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	assert_eq(p.story_text(), "", "no story on the briefing card")
	_start_first_level(p)
	await get_tree().process_frame
	assert_string_contains(p.story_text(), "Camp Dune")

func test_attempts_are_remembered_per_skill() -> void:
	var m := _main()
	await get_tree().process_frame
	m.open_lesson(0)
	var p: LessonPlayer = m.current_player()
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	_start_first_level(p)
	await get_tree().process_frame
	p.current_game().apply_reference()
	p.current_game()._process(10.0)
	assert_true(m.store.memory.has_skill("gravity"))
	assert_eq(m.store.memory.attempts("gravity"), 1)
	assert_eq(m.store.memory.correct("gravity"), 1)


# ---- Practice, review and the final challenge --------------------------------

func test_a_practice_node_can_be_played_and_saves_stars_and_memory() -> void:
	var m := _main()
	await get_tree().process_frame
	m.open_node(3)  # Practice 1
	var p: LessonPlayer = m.current_player()
	assert_string_contains(p.title_text(), "Practice")
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	var guard := 0
	var cards: Array = []
	while not p.is_summary() and guard < 60:
		guard += 1
		var btn := p.primary_button()
		if btn.visible and p.prompt_text() in CARD_PROMPTS:
			cards.append(p.prompt_text())
			btn.pressed.emit()
		elif btn.visible:
			btn.pressed.emit()
		else:
			p.current_game().apply_reference()
			p.current_game()._process(10.0)
		await get_tree().process_frame
	assert_eq(cards, ["Mission briefing", "What we learned"], "no naming card in practice")
	p.leave_button().pressed.emit()
	await get_tree().process_frame
	assert_eq(m.store.stars(m.nodes[3].id), 3)
	assert_true(m.store.memory.has_skill("orbit"))

func test_a_node_unlocks_after_the_one_before_it() -> void:
	var m := _main()
	await get_tree().process_frame
	for i in 3:
		m.store.record(m.lessons[i].id, 1)
	m.show_map()
	await get_tree().process_frame
	var stones := _lesson_buttons(m)
	assert_false(stones[3].disabled, "Practice 1 opens after lesson 3")
	assert_true(stones[4].disabled, "lesson 4 waits for Practice 1")

func test_stones_show_p_r_and_f_for_the_extra_nodes() -> void:
	var m := _main()
	await get_tree().process_frame
	var stones := _lesson_buttons(m)
	assert_eq(stones[3].text, "P")
	assert_eq(stones[10].text, "R")
	assert_eq(stones[11].text, "F")
	assert_eq(stones[0].text, "1")

# ---- Maths panel and extra credit ------------------------------------------------

func test_the_maths_panel_is_open_on_guided_levels_and_shows_the_answer() -> void:
	var m := _main()
	await get_tree().process_frame
	m.open_lesson(0)
	var p: LessonPlayer = m.current_player()
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	_start_first_level(p)
	await get_tree().process_frame
	var panel: MathsPanel = p.maths_panel()
	assert_not_null(panel)
	assert_true(panel.is_open(), "open by default on a play level")
	assert_string_contains(panel.shown_text(), "Mission maths")

func test_typing_the_answer_first_time_earns_calculated_extra_credit() -> void:
	var m := _main()
	await get_tree().process_frame
	m.open_lesson(0)
	var p: LessonPlayer = m.current_player()
	p.size = Vector2(1080, 1920)
	await get_tree().process_frame
	_start_first_level(p)
	await get_tree().process_frame
	# Level 1 is free play; continue to level 2 (the first crate).
	p.current_game().apply_reference()
	p.current_game()._process(10.0)
	p.primary_button().pressed.emit()
	await get_tree().process_frame
	var g: SlingshotGame = p.current_game()
	var r := MissionMaths.recipe(g.level)
	p.maths_panel().type_launch(r.needed.speed, r.needed.angle)
	g._process(10.0)
	assert_string_contains(p.status_text(), "Calculated")
