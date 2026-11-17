extends GutTest

func test_idle_loops_through_its_frames() -> void:
	var first := MeerkitAnims.frame_name("idle", 0.0)
	assert_eq(first, "idle_0")
	var period: float = float(MeerkitAnims.ANIMS.idle.frames.size()) / float(MeerkitAnims.ANIMS.idle.fps)
	assert_eq(MeerkitAnims.frame_name("idle", period), first, "one full cycle later it is back at the start")
	assert_ne(MeerkitAnims.frame_name("idle", 1.0 / float(MeerkitAnims.ANIMS.idle.fps) + 0.01), first, "and it does advance")

func test_hit_plays_once_and_holds_the_last_frame() -> void:
	assert_eq(MeerkitAnims.frame_name("hit", 0.0), "hit_0")
	var last := MeerkitAnims.frame_name("hit", 100.0)
	assert_eq(last, "hit_6")
	assert_eq(MeerkitAnims.frame_name("hit", 5000.0), last)

func test_an_unknown_animation_falls_back_to_idle() -> void:
	assert_eq(MeerkitAnims.frame_name("nonsense", 0.0), "idle_0")

func test_a_negative_time_is_treated_as_the_start() -> void:
	assert_eq(MeerkitAnims.frame_name("jump", -3.0), "jump_0")

func test_every_frame_an_animation_uses_exists_as_a_file() -> void:
	var names := MeerkitAnims.all_frame_names()
	assert_gt(names.size(), 30)
	for n in names:
		assert_true(ResourceLoader.exists("res://art/meerkit/%s.png" % n), n)

func test_frames_load_as_textures_of_the_cell_size() -> void:
	var tex := Mascot.texture("idle_4")
	assert_not_null(tex)
	assert_eq(tex.get_size(), Vector2(300, 284))

func test_the_skin_decides_whether_sprites_are_used() -> void:
	assert_true(Mascot.uses_sprites("meerkat"))
	assert_false(Mascot.uses_sprites("kitten"), "the kitten skin keeps its drawn art")

func test_each_card_and_game_picks_an_animation_that_exists() -> void:
	for a in ["idle", "wave", "move", "action", "jump", "hit"]:
		assert_true(MeerkitAnims.ANIMS.has(a), a)
