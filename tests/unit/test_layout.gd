extends GutTest
## Screen layout of every mission: the story prop must not crowd the meerkit at
## the launch point, and both must be on screen. Measured in the game's own view
## on a phone-sized play area.

const STAGE := Vector2(1040.0, 1300.0)
const MIN_GAP_PX := 150.0
const EDGE_PX := 40.0


func _all_levels() -> Array:
	var out: Array = []
	for lesson in LessonLibrary.load_all("res://lessons/unit1").lessons:
		out.append_array(lesson.levels)
	for skill in LevelTemplates.SKILLS:
		for s in 30:
			out.append(LevelTemplates.make(skill, s, false))
			out.append(LevelTemplates.make(skill, s, true))
	return out


func _view(lv: Dictionary) -> WorldView:
	var area := STAGE if lv.control == "slingshot" else STAGE - Vector2(0.0, 200.0)
	return WorldView.for_level(lv, area)


func _has_marker(lv: Dictionary) -> bool:
	return lv.get("story", {}).get("marker", "") != ""


func test_story_props_do_not_crowd_the_launch_point() -> void:
	var crowded: Array = []
	for lv in _all_levels():
		if not _has_marker(lv):
			continue
		var view := _view(lv)
		var origin := view.to_screen(LevelSim.start_pos(lv))
		var prop := view.to_screen(MarkerArt.marker_world_pos(lv))
		var gap := origin.distance_to(prop)
		if gap < MIN_GAP_PX:
			crowded.append("%s (%d px)" % [lv.id, roundi(gap)])
	assert_eq(crowded, [], "props too close to the meerkit")


func test_props_and_the_launch_point_are_on_screen() -> void:
	var off: Array = []
	var area := Rect2(Vector2(EDGE_PX, EDGE_PX), STAGE - Vector2(EDGE_PX, EDGE_PX) * 2.0)
	for lv in _all_levels():
		var view := _view(lv)
		if not area.has_point(view.to_screen(LevelSim.start_pos(lv))):
			off.append("%s launch point" % lv.id)
		if _has_marker(lv) and not area.has_point(view.to_screen(MarkerArt.marker_world_pos(lv))):
			off.append("%s prop" % lv.id)
	assert_eq(off, [], "things drawn off screen")


func test_landing_zones_are_wide_enough_to_hit() -> void:
	var narrow: Array = []
	for lv in _all_levels():
		var view := _view(lv)
		for g in lv.goals:
			if g.type == "land_in_zone":
				var width_px: float = deg_to_rad(2.0 * g.half_width_deg) * lv.planet.radius * view.scale
				if width_px < 40.0:
					narrow.append("%s (%d px)" % [lv.id, roundi(width_px)])
	assert_eq(narrow, [], "zones too small to see and hit")
