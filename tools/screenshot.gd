extends SceneTree
## Dev tool: renders key screens to PNG files. Run under a display:
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/screenshot.gd -- <out_dir>
## Not part of the shipped app or the test suite.

var out_dir := "/tmp"
var main: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	root.size = Vector2i(540, 960)
	main = load("res://app/main.tscn").instantiate()
	main.store_path = "user://shot_progress.json"
	root.add_child(main)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(3)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " ", img.get_size())


func _run() -> void:
	await _frames(5)
	await _shot("01_map")
	for lesson_index in [0, 1, 4, 5]:
		main.open_lesson(lesson_index)
		await _frames(5)
		var p: LessonPlayer = main.current_player()
		await _shot("lesson%d_0_intro" % (lesson_index + 1))
		p.primary_button().pressed.emit()
		await _frames(3)
		await _shot("lesson%d_a_play" % (lesson_index + 1))
		var g := p.current_game()
		if g is SlingshotGame:
			var ref: Dictionary = g.level.reference
			g._state = SlingshotGame.State.DRAGGING
			g._pull = -LevelSim.velocity_from(ref.prograde, ref.radial) / float(g.level.max_speed) * SlingshotGame.MAX_PULL_PX
			await _shot("lesson%d_b_drag" % (lesson_index + 1))
		else:
			g._thrust = 1
			await _frames(30)
			await _shot("lesson%d_b_burn" % (lesson_index + 1))
			g._thrust = 0
		# Fast-forward to the naming card.
		var guard := 0
		while guard < 20 and not (p.primary_button().visible and p.primary_button().text == "Got it"):
			guard += 1
			if p.primary_button().visible:
				p.primary_button().pressed.emit()
			else:
				p.current_game().apply_reference()
				p.current_game()._process(10.0)
			await _frames(2)
		await _shot("lesson%d_c_card" % (lesson_index + 1))
		# Carry on to the recap.
		guard = 0
		while guard < 30 and p.prompt_text() != "What we learned":
			guard += 1
			if p.primary_button().visible:
				p.primary_button().pressed.emit()
			else:
				p.current_game().apply_reference()
				p.current_game()._process(10.0)
			await _frames(2)
		await _shot("lesson%d_d_recap" % (lesson_index + 1))
		main.show_map()
		await _frames(2)
	quit()
