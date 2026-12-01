extends SceneTree
## Dev tool: plays the whole game like a player, through real injected touch events,
## and reports what happened. Run under a virtual display:
##   xvfb-run -a -s "-screen 0 540x960x24" godot --path . --rendering-driver opengl3 \
##       -s tools/playtest.gd -- <out_dir>
## The bot knows each level's stored reference solution and tries to execute it with
## taps, drags and holds (a little noisy, like a person). After three misses on a level
## it uses the reference directly and flags the level as one the input path struggled with.

const SPEED := 2.5
const MAX_TRIES := 3

var out_dir := "/tmp"
var main: Node
var scale := Vector2.ONE
var rng := RandomNumberGenerator.new()
var report: Array = []
var shot_count := 0
var seen_screens := {}
var video := false  # recording with --write-movie: show a caption and log chapters
var caption: Label
var chapters: Array = []  # [frame, title] for each node, for the video's chapter marks
var calculated_runs := 0  # levels the bot solved by typing into the flight computer


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	rng.seed = int(args[1]) if args.size() > 1 else 42
	video = args.size() > 2 and args[2] == "video"
	root.size = Vector2i(540, 960)
	main = load("res://app/main.tscn").instantiate()
	# Start from a fresh save so earlier runs cannot change the map.
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest.json"))
	main.store_path = "user://playtest.json"
	root.add_child(main)
	if video:
		var layer := CanvasLayer.new()
		layer.layer = 100
		caption = Label.new()
		caption.position = Vector2(16, 1880)
		caption.add_theme_font_size_override("font_size", 26)
		caption.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		caption.add_theme_color_override("font_outline_color", Color.BLACK)
		caption.add_theme_constant_override("outline_size", 6)
		layer.add_child(caption)
		root.add_child.call_deferred(layer)
	_run.call_deferred()


func _log(s: String) -> void:
	print("PT: ", s)


func _caption(text: String) -> void:
	if caption != null:
		caption.text = "playtest  " + text


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(2)
	shot_count += 1
	var img := root.get_texture().get_image()
	img.save_png("%s/pt_%02d_%s.png" % [out_dir, shot_count, name])


## Take a screenshot the first time a kind of screen is seen.
func _shot_once(key: String) -> void:
	if not seen_screens.has(key):
		seen_screens[key] = true
		await _shot(key)


func _window_pos(canvas_pos: Vector2) -> Vector2:
	return canvas_pos * scale


func _touch(canvas_pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = _window_pos(canvas_pos)
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _drag_to(canvas_pos: Vector2, from: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = _window_pos(canvas_pos)
	ev.relative = _window_pos(canvas_pos - from)
	Input.parse_input_event(ev)


func _tap(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	await _touch(p, true)
	await _frames(2)
	await _touch(p, false)
	await _frames(2)


func _find_buttons(text: String) -> Array:
	var out: Array = []
	for b in main.find_children("*", "Button", true, false):
		if b.visible and b.text == text and not b.disabled:
			out.append(b)
	return out


# ---- Playing a level ------------------------------------------------------------------

func _play_slingshot(g: SlingshotGame, noise: float) -> void:
	var ref: Dictionary = g.level.reference
	var vel := LevelSim.velocity_from(ref.prograde, ref.radial)
	var pull := -vel / float(g.level.max_speed) * SlingshotGame.MAX_PULL_PX
	pull += Vector2(rng.randf_range(-noise, noise), rng.randf_range(-noise, noise))
	var origin := g.get_global_rect().position + g._origin()
	await _touch(origin, true)
	await _frames(1)
	var last := origin
	for i in range(1, 7):
		var p := origin + pull * (float(i) / 6.0)
		await _drag_to(p, last)
		last = p
		await _frames(1)
	await _frames(2)
	await _touch(origin + pull, false)


func _play_aim(g: LaunchBurnGame, noise: float) -> void:
	var ref: Dictionary = g.level.reference
	var vel := LevelSim.velocity_from(ref.prograde, ref.radial)
	var pull := -vel / float(g.level.max_speed) * SlingshotGame.MAX_PULL_PX
	pull += Vector2(rng.randf_range(-noise, noise), rng.randf_range(-noise, noise))
	var origin := g.get_global_rect().position + g._view().to_screen(LevelSim.start_pos(g.level))
	await _touch(origin, true)
	await _frames(1)
	var last := origin
	for i in range(1, 7):
		var p := origin + pull * (float(i) / 6.0)
		await _drag_to(p, last)
		last = p
		await _frames(1)
	await _touch(origin + pull, false)
	await _frames(2)


## Warp towards `target_time`, then burn per the reference plan.
func _play_burn(g: BurnGame, plan: Dictionary) -> void:
	var guard := 0
	while g._time < float(plan.start) - 0.25 and guard < 6000:
		guard += 1
		var remaining := float(plan.start) - g._time
		var w: float = g._warps[g._warp_idx]
		var want := 0
		for i in g._warps.size():
			if remaining / float(g._warps[i]) >= 2.0:
				want = i
		if g._warp_idx != want:
			await _tap(g._btn_warp)
		else:
			await _frames(1)
	var button: Button = g._btn_pro if plan.dir == "prograde" else g._btn_retro
	var p := button.get_global_rect().get_center()
	await _touch(p, true)
	guard = 0
	while g._burn_time < float(plan.duration) - 0.03 and guard < 4000 and not g._locked:
		guard += 1
		await _frames(1)
	await _touch(p, false)
	await _frames(2)


## Play a launch-then-burn mission like a person: aim roughly, then read the gauges.
## Uses only what is on screen (the Highest/Lowest numbers, the orbit, the time).
func _play_human_adjust(g: LaunchBurnGame, noise: float) -> void:
	await _shot_once("launchburn_aim")
	var radius: float = g.level.planet.radius
	var mu: float = g.level.planet.mu
	var band_lo := 0.0
	var band_hi := 0.0
	var wants_round := false
	for goal in g.level.goals:
		if goal.type == "apoapsis_alt_between":
			band_lo = goal.min
			band_hi = goal.max
		if goal.type == "eccentricity_below":
			wants_round = true
	await _play_aim(g, noise)
	if g.is_aiming():
		return
	# Launching to a height (then circularising) needs the launch itself in the band:
	# read the Highest gauge and tap Re-aim until it is, like a person would.
	var reaims := 0
	while wants_round and reaims < 6:
		var apo: float = OrbitMath.elements(mu, g._pos, g._vel).apoapsis - radius
		if apo >= band_lo and apo <= band_hi:
			break
		reaims += 1
		await _tap(g._btn_reaim)
		await _play_aim(g, 0.8)
		if g.is_aiming():
			return
	if reaims > 0:
		_log("  human re-aimed %d time(s) to get the launch into the band" % reaims)
	await _shot_once("launchburn_burn_phase")
	if not wants_round:
		# Trim: burn towards the middle of the band until the Highest gauge is inside it.
		var mid := (band_lo + band_hi) * 0.5
		var now: float = OrbitMath.elements(mu, g._pos, g._vel).apoapsis - radius
		var button: Button = g._btn_retro if now > mid else g._btn_pro
		var p := button.get_global_rect().get_center()
		await _touch(p, true)
		var guard := 0
		while guard < 3000 and not g._locked:
			guard += 1
			await _frames(1)
			var apo: float = OrbitMath.elements(mu, g._pos, g._vel).apoapsis - radius
			if absf(apo - mid) < (band_hi - band_lo) * 0.18 or (now > mid) != (apo > mid):
				break
		await _touch(p, false)
		await _frames(2)
		return
	# Transfer: warp up to the high point, then burn prograde until the orbit is round.
	var guard2 := 0
	var has_climbed := false  # the launch point is the LOW point: wait until it has climbed and turned over
	while guard2 < 8000:
		guard2 += 1
		var rv := g._pos.dot(g._vel)
		var cos_angle := rv / maxf(g._pos.length() * g._vel.length(), 1.0)
		if rv > 1.0:
			has_climbed = true
		if has_climbed and rv <= 0.0:
			break
		var want := 0
		if absf(cos_angle) > 0.2:
			want = g._warps.size() - 1
		elif absf(cos_angle) > 0.05:
			want = maxi(g._warps.size() - 2, 0)
		if g._warp_idx != want:
			await _tap(g._btn_warp)
		else:
			await _frames(1)
	var pro := g._btn_pro.get_global_rect().get_center()
	await _touch(pro, true)
	var best := 9.0
	var burn_guard := 0
	while burn_guard < 4000 and not g._locked:
		burn_guard += 1
		await _frames(1)
		var ecc: float = OrbitMath.elements(mu, g._pos, g._vel).eccentricity
		if ecc > best + 0.002:
			break  # it started getting worse: past the best moment
		best = minf(best, ecc)
		if ecc < 0.012:
			break
	await _touch(pro, false)
	await _frames(2)


## On the first lesson's target levels, do the maths like a keen learner: open
## the panel, type the recipe's numbers and tap Launch.
func _should_calculate(g: SlingshotGame) -> bool:
	if main.current_player() == null or main.current_player().maths_panel() == null:
		return false
	var r := MissionMaths.recipe(g.level)
	return g.level.id.begins_with("u1l1") and r.get("needed", {}).has("speed")


func _play_calculated(p: LessonPlayer, g: SlingshotGame) -> void:
	var panel: MathsPanel = p.maths_panel()
	if not panel.is_open():
		await _tap(panel._toggle)
	await _frames(3)
	var r := MissionMaths.recipe(g.level)
	panel._speed.text = str(snappedf(r.needed.speed, 0.1))
	panel._angle.text = str(snappedf(r.needed.angle, 0.1))
	await _shot_once("maths_typed_" + str(MissionMaths.mode_for(g.level)))
	var launch_btn: Button = panel._launch_row.get_child(2)
	await _tap(launch_btn)
	await _frames(3)
	if g.history.entries.is_empty():
		_log("  PROBLEM: tapping Launch in the flight computer did not launch (%s)" % panel._msg.text)
		await _play_slingshot(g, 1.5)
		return
	var guard := 0
	while not p.primary_button().visible and guard < 600:
		guard += 1
		await _frames(2)
	if "Calculated" in p.status_text():
		calculated_runs += 1
	_log("  level %s by flight computer: %s" % [g.level.id, p.status_text()])


func _play_level(p: LessonPlayer, g: MiniGame, attempt: int) -> void:
	var noise := 3.0 if attempt == 1 else 1.5
	if g is LaunchBurnGame:
		await _play_human_adjust(g, noise)
	elif g is BurnGame:
		await _shot_once("burn_%s" % g.level.get("skill", "lesson"))
		await _play_burn(g, g.level.reference.plan[0])
	elif g is SlingshotGame and attempt == 1 and _should_calculate(g):
		await _play_calculated(p, g)
	elif g is SlingshotGame:
		await _play_slingshot(g, noise)
	# Wait for the result panel (a slingshot needs its flight animation).
	var guard := 0
	while not p.primary_button().visible and guard < 600:
		guard += 1
		await _frames(2)


func _play_node(index: int) -> void:
	var node: Dictionary = main.nodes[index]
	chapters.append([Engine.get_frames_drawn(), "%s (%s)" % [node.id, node.kind]])
	_caption(node.id)
	var started := Time.get_ticks_msec()
	var p: LessonPlayer = main.current_player()
	var wall0 := Time.get_ticks_msec()
	var levels_log: Array = []
	var tries := {}
	var guard := 0
	await _shot_once("screen_" + p.prompt_text().to_lower().replace(" ", "_"))
	while not p.is_summary() and guard < 600:
		guard += 1
		await _frames(2)
		if not is_instance_valid(p):
			_log("player vanished mid-lesson!")
			break
		var prompt := p.prompt_text()
		if p.primary_button().visible:
			if prompt in ["Mission briefing", "New word", "What we learned"]:
				await _shot_once("card_" + prompt.to_lower().replace(" ", "_"))
			elif p.primary_button().text == "Try again":
				var gid: String = p.current_game().level.id if p.current_game() != null else "?"
				tries[gid] = int(tries.get(gid, 0)) + 1
				levels_log.append({"id": gid, "result": "missed", "status": p.status_text()})
			await _tap(p.primary_button())
			continue
		var g := p.current_game()
		if g == null:
			continue
		var id: String = g.level.id
		var attempt := int(tries.get(id, 0)) + 1
		if attempt > MAX_TRIES:
			_log("  level %s: %d misses by touch, using the reference directly" % [id, MAX_TRIES])
			levels_log.append({"id": id, "result": "bot_gave_up"})
			g.apply_reference()
			if g is SlingshotGame:
				g._process(10.0)
			tries[id] = -100
			await _frames(3)
			continue
		_caption("%s  level %s  try %d" % [node.id, id, attempt])
		await _play_level(p, g, attempt)
	var passed := p.is_summary()
	if passed:
		await _shot_once("summary")
	report.append({"node": node.id, "kind": node.kind, "ok": passed, "misses": levels_log, "wall_s": snappedf((Time.get_ticks_msec() - wall0) / 1000.0, 0.1)})
	_log("node %s (%s): %s, %d miss events, %.1fs wall" % [node.id, node.kind, "completed" if passed else "STUCK", levels_log.size(), (Time.get_ticks_msec() - started) / 1000.0])


func _run() -> void:
	await _frames(5)
	scale = Vector2(root.size) / Vector2(root.content_scale_size)
	_log("window %s, canvas %s, touch scale %s" % [root.size, root.content_scale_size, scale])
	Engine.time_scale = SPEED
	await _shot("map_start")
	var stones := main.find_children("*", "StoneButton", true, false)
	_log("%d stones on the path" % stones.size())

	# Open the first node the way a player does: tap its stone, then Start.
	await _tap(stones[0])
	var starts := _find_buttons("Start")
	if starts.is_empty():
		_log("PROBLEM: tapping the first stone did not show a Start button")
		quit(1)
		return
	await _shot("stone_preview")
	await _tap(starts[0])
	await _frames(3)

	# Android back button once, mid-lesson, then return through the map.
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_log("android back left the lesson: player is %s" % ("gone, map showing" if main.current_player() == null else "STILL OPEN"))
	stones = main.find_children("*", "StoneButton", true, false)
	await _tap(stones[0])
	await _tap(_find_buttons("Start")[0])
	await _frames(3)

	# Play every node in order, chaining through "Next lesson".
	for i in main.nodes.size():
		if main.current_player() == null:
			_log("PROBLEM: no player before node %d" % i)
			break
		await _play_node(i)
		var p: LessonPlayer = main.current_player()
		if p == null:
			break
		if i < main.nodes.size() - 1:
			var nxt := p.primary_button()
			if nxt.text != "Next lesson":
				_log("PROBLEM: expected Next lesson after node %d, got '%s'" % [i, nxt.text])
			await _tap(nxt)
			await _frames(4)
		else:
			await _tap(p.leave_button())
			await _frames(4)
	await _shot("map_end")

	var done := 0
	var stars_total := 0
	for n in main.nodes:
		if main.store.stars(n.id) > 0:
			done += 1
		stars_total += main.store.stars(n.id)
	_log("DONE: %d of %d nodes have stars, %d stars in total" % [done, main.nodes.size(), stars_total])
	var memory_summary := {}
	for s in LevelTemplates.SKILLS:
		memory_summary[s] = "%d/%d" % [main.store.memory.correct(s), main.store.memory.attempts(s)]
	_log("skill memory (correct/attempts): %s" % str(memory_summary))
	var f := FileAccess.open(out_dir + "/playtest_report.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	_log("levels solved by the flight computer: %d" % calculated_runs)
	if video:
		var c := FileAccess.open(out_dir + "/chapters.json", FileAccess.WRITE)
		c.store_string(JSON.stringify({"frames": Engine.get_frames_drawn(), "chapters": chapters}))
		c.close()
	quit()
