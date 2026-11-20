extends GutTest

const PATH := "user://test_progress.json"

func before_each() -> void:
	for p in [PATH, PATH + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

func test_new_store_has_no_stars() -> void:
	var s := ProgressStore.new(PATH)
	s.load_from_disk()
	assert_eq(s.stars("u1l1"), 0)

func test_record_keeps_best_and_round_trips() -> void:
	var s := ProgressStore.new(PATH)
	s.load_from_disk()
	s.record("u1l1", 2)
	s.record("u1l1", 1)
	assert_eq(s.stars("u1l1"), 2)
	s.save()
	var s2 := ProgressStore.new(PATH)
	s2.load_from_disk()
	assert_eq(s2.stars("u1l1"), 2)

func test_first_lesson_always_unlocked_next_needs_a_star() -> void:
	var s := ProgressStore.new(PATH)
	s.load_from_disk()
	var ids := ["a", "b", "c"]
	assert_true(s.is_unlocked(ids, 0))
	assert_false(s.is_unlocked(ids, 1))
	s.record("a", 1)
	assert_true(s.is_unlocked(ids, 1))
	assert_false(s.is_unlocked(ids, 2))

func test_corrupt_file_is_backed_up_and_reset() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	var s := ProgressStore.new(PATH)
	s.load_from_disk()
	assert_eq(s.stars("anything"), 0)
	assert_true(FileAccess.file_exists(PATH + ".bak"), "corrupt file kept as .bak")
	s.record("a", 3)
	s.save()
	var s2 := ProgressStore.new(PATH)
	s2.load_from_disk()
	assert_eq(s2.stars("a"), 3)

func test_wrong_shape_json_is_treated_as_corrupt() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("[1,2,3]")
	f.close()
	var s := ProgressStore.new(PATH)
	s.load_from_disk()
	assert_eq(s.stars("a"), 0)
	assert_true(FileAccess.file_exists(PATH + ".bak"))

func test_skin_defaults_to_meerkat_and_round_trips() -> void:
	var s := ProgressStore.new(PATH)
	s.load_from_disk()
	assert_eq(s.skin, "meerkat")
	s.skin = "kitten"
	s.save()
	var s2 := ProgressStore.new(PATH)
	s2.load_from_disk()
	assert_eq(s2.skin, "kitten")

func test_kitten_skin_unlocks_when_every_lesson_has_a_star() -> void:
	var s := ProgressStore.new(PATH)
	s.load_from_disk()
	var ids := ["a", "b"]
	assert_false(s.all_complete(ids))
	s.record("a", 1)
	assert_false(s.all_complete(ids))
	s.record("b", 3)
	assert_true(s.all_complete(ids))

func test_concept_memory_is_saved_and_loaded() -> void:
	var s := ProgressStore.new(PATH)
	s.load_from_disk()
	s.memory.record("gravity", true, 1000.0)
	s.save()
	var s2 := ProgressStore.new(PATH)
	s2.load_from_disk()
	assert_true(s2.memory.has_skill("gravity"))
	assert_eq(s2.memory.attempts("gravity"), 1)

func test_an_old_save_without_memory_still_loads() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string('{"version":1,"lessons":{"a":2},"skin":"meerkat"}')
	f.close()
	var s := ProgressStore.new(PATH)
	s.load_from_disk()
	assert_eq(s.stars("a"), 2)
	assert_false(s.memory.has_skill("gravity"))
