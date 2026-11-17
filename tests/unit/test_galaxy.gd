extends GutTest

# ---- TiltTracker -------------------------------------------------------------

func test_first_reading_is_the_resting_pose() -> void:
	var t := TiltTracker.new()
	var off := t.update(Vector3(0.0, -9.8, 0.0), 0.016)
	assert_eq(off, Vector2.ZERO)

func test_tilting_moves_the_offset_in_the_direction_of_the_tilt() -> void:
	var t := TiltTracker.new()
	t.update(Vector3(0.0, -9.8, 0.0), 0.016)
	var off := Vector2.ZERO
	for i in 10:
		off = t.update(Vector3(3.0, -9.8, 0.0), 0.05)
	assert_gt(off.x, 0.3, "tilted right")
	for i in 10:
		off = t.update(Vector3(-3.0, -9.8, 0.0), 0.05)
	assert_lt(off.x, -0.1, "tilted left")

func test_holding_a_pose_lets_the_offset_settle_back() -> void:
	var t := TiltTracker.new()
	t.update(Vector3(0.0, -9.8, 0.0), 0.016)
	for i in 10:
		t.update(Vector3(4.0, -9.8, 0.0), 0.05)
	var off := Vector2.ONE
	for i in 400:
		off = t.update(Vector3(4.0, -9.8, 0.0), 0.05)
	assert_lt(off.length(), 0.08, "relaxes after 20 seconds of holding still")

func test_the_offset_never_exceeds_one() -> void:
	var t := TiltTracker.new()
	t.update(Vector3(0.0, -9.8, 0.0), 0.016)
	for i in 30:
		var off := t.update(Vector3(60.0, 40.0, 0.0), 0.05)
		assert_lte(off.length(), 1.0001)

func test_no_sensor_reading_means_no_offset_and_no_nan() -> void:
	var t := TiltTracker.new()
	for i in 20:
		var off := t.update(Vector3.ZERO, 0.016)
		assert_eq(off, Vector2.ZERO)
		assert_false(is_nan(off.x))

# ---- Parallax ----------------------------------------------------------------

func test_far_layers_move_less_than_near_layers() -> void:
	var tilt := Vector2(1.0, 0.0)
	var far := Parallax.layer_offset(tilt, 0.0, 0.15)
	var near := Parallax.layer_offset(tilt, 0.0, 0.6)
	assert_gt(near.length(), far.length())

func test_no_tilt_and_no_scroll_means_no_movement() -> void:
	assert_eq(Parallax.layer_offset(Vector2.ZERO, 0.0, 0.5), Vector2.ZERO)

func test_scrolling_down_moves_layers_up_by_depth() -> void:
	var near := Parallax.layer_offset(Vector2.ZERO, 400.0, 0.6)
	var far := Parallax.layer_offset(Vector2.ZERO, 400.0, 0.15)
	assert_lt(near.y, far.y, "near layers shift up more")
	assert_lt(far.y, 0.0)

func test_wrap_keeps_a_point_inside_the_area() -> void:
	var p := Parallax.wrap(Vector2(-30.0, 2500.0), Vector2(1000.0, 2000.0))
	assert_between(p.x, 0.0, 1000.0)
	assert_between(p.y, 0.0, 2000.0)

# ---- StarField ---------------------------------------------------------------

func test_star_layers_are_deterministic_and_inside_the_unit_square() -> void:
	var a := StarField.layers(5)
	var b := StarField.layers(5)
	assert_eq(a.size(), 3)
	assert_eq(a[0].stars[0], b[0].stars[0])
	for layer in a:
		assert_gt(layer.stars.size(), 10)
		for s in layer.stars:
			assert_between(s.x, 0.0, 1.0)
			assert_between(s.y, 0.0, 1.0)
			assert_gt(s.z, 0.0, "star size")

func test_deeper_star_layers_are_nearer_and_have_larger_stars() -> void:
	var l := StarField.layers(1)
	assert_gt(l[2].depth, l[0].depth)
	assert_gt(l[2].stars[0].z, l[0].stars[0].z)

func test_floating_objects_have_varied_kinds_and_depths() -> void:
	var objs := StarField.objects(3)
	assert_gte(objs.size(), 6)
	var kinds := {}
	for o in objs:
		kinds[o.kind] = true
		assert_between(o.depth, 0.1, 0.9)
	assert_gte(kinds.size(), 4, "planets, asteroids, comets, satellites and so on")

# ---- PathLayout --------------------------------------------------------------

func test_stones_wind_down_the_path_inside_the_margins() -> void:
	var pts := PathLayout.positions(7, 1080.0, 120.0, 300.0)
	assert_eq(pts.size(), 7)
	for i in pts.size():
		assert_between(pts[i].x, 190.0, 1080.0 - 190.0, "stone %d leaves room for its label" % i)
		if i > 0:
			assert_almost_eq(pts[i].y - pts[i - 1].y, 300.0, 0.01)
	var xs := {}
	for p in pts:
		xs[roundi(p.x)] = true
	assert_gt(xs.size(), 3, "the path winds, it is not a straight line")

func test_content_height_covers_every_stone() -> void:
	var pts := PathLayout.positions(7, 1080.0, 120.0, 300.0)
	assert_gt(PathLayout.content_height(pts, 200.0), pts[6].y + 150.0)
