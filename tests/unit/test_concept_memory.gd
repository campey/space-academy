extends GutTest

const DAY := 86400.0

func test_an_unseen_skill_has_no_recall() -> void:
	var m := ConceptMemory.new()
	assert_eq(m.recall("gravity", 1000.0), 0.0)
	assert_false(m.has_skill("gravity"))

func test_recall_is_full_right_after_a_success() -> void:
	var m := ConceptMemory.new()
	m.record("gravity", true, 0.0)
	assert_almost_eq(m.recall("gravity", 0.0), 1.0, 0.001)

func test_recall_halves_after_one_half_life() -> void:
	var m := ConceptMemory.new()
	m.record("gravity", true, 0.0)
	var h := m.half_life_days("gravity")
	assert_almost_eq(m.recall("gravity", h * DAY), 0.5, 0.01)
	assert_almost_eq(m.recall("gravity", 2.0 * h * DAY), 0.25, 0.01)

func test_a_success_lengthens_the_half_life_a_miss_shortens_it() -> void:
	var m := ConceptMemory.new()
	m.record("orbit", true, 0.0)
	var h1 := m.half_life_days("orbit")
	m.record("orbit", true, 100.0)
	var h2 := m.half_life_days("orbit")
	assert_gt(h2, h1, "remembering makes the memory last longer")
	m.record("orbit", false, 200.0)
	assert_lt(m.half_life_days("orbit"), h2, "a miss shortens it")

func test_the_half_life_stays_within_bounds() -> void:
	var m := ConceptMemory.new()
	for i in 60:
		m.record("a", true, float(i))
	assert_lte(m.half_life_days("a"), ConceptMemory.MAX_HALF_LIFE_DAYS)
	for i in 60:
		m.record("b", false, float(i))
	assert_gte(m.half_life_days("b"), ConceptMemory.MIN_HALF_LIFE_DAYS)

func test_weakest_picks_the_lowest_recall_and_ignores_nothing_unseen() -> void:
	var m := ConceptMemory.new()
	m.record("gravity", true, 0.0)
	m.record("orbit", true, 5.0 * DAY)
	# At day 6: gravity was seen 6 days ago, orbit 1 day ago, escape never.
	var weakest := m.weakest(["gravity", "orbit", "escape"], 2, 6.0 * DAY)
	assert_eq(weakest[0], "escape", "never seen is the weakest")
	assert_eq(weakest[1], "gravity")
	assert_eq(weakest.size(), 2)

func test_counts_are_kept() -> void:
	var m := ConceptMemory.new()
	m.record("gravity", true, 0.0)
	m.record("gravity", false, 1.0)
	m.record("gravity", true, 2.0)
	assert_eq(m.attempts("gravity"), 3)
	assert_eq(m.correct("gravity"), 2)

func test_it_round_trips_through_a_dictionary() -> void:
	var m := ConceptMemory.new()
	m.record("gravity", true, 10.0)
	m.record("orbit", false, 20.0)
	var m2 := ConceptMemory.new()
	m2.from_dict(m.to_dict())
	assert_eq(m2.attempts("gravity"), 1)
	assert_almost_eq(m2.half_life_days("orbit"), m.half_life_days("orbit"), 0.0001)
	assert_almost_eq(m2.recall("gravity", 10.0 + DAY), m.recall("gravity", 10.0 + DAY), 0.0001)

func test_garbage_input_is_ignored_not_fatal() -> void:
	var m := ConceptMemory.new()
	m.from_dict({"x": "nope", "y": {"half_life": "bad"}, "z": 5})
	assert_false(m.has_skill("x"))
	m.from_dict({})
	assert_false(m.has_skill("y"))

func test_equally_weak_skills_keep_the_order_given() -> void:
	var m := ConceptMemory.new()
	var weakest := m.weakest(["gravity", "apoapsis", "orbit", "ellipse"], 3, 0.0)
	assert_eq(weakest, ["gravity", "apoapsis", "orbit"])
