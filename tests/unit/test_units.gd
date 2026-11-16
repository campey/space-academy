extends GutTest

func test_metres_per_second_to_kmh() -> void:
	assert_eq(Units.kmh(1000.0), 3600.0)
	assert_almost_eq(Units.kmh(2581.99), 9295.2, 0.1)

func test_kmh_text_rounds_and_groups_thousands() -> void:
	assert_eq(Units.kmh_text(2995.0), "10,782 km/h")
	assert_eq(Units.kmh_text(100.0), "360 km/h")
	assert_eq(Units.kmh_text(0.0), "0 km/h")
	assert_eq(Units.kmh_text(300000.0), "1,080,000 km/h")

func test_mps_text_rounds_and_groups_thousands() -> void:
	assert_eq(Units.mps_text(2995.4), "2,995 m/s")
	assert_eq(Units.mps_text(832.0), "832 m/s")

func test_speed_text_shows_both_units_for_learning() -> void:
	assert_eq(Units.speed_text(2995.0), "10,782 km/h (2,995 m/s)")
	assert_eq(Units.speed_text(1825.74), "6,573 km/h (1,826 m/s)")
	assert_eq(Units.speed_text(0.0), "0 km/h (0 m/s)")

func test_delta_v_text_is_signed_in_both_units() -> void:
	assert_eq(Units.delta_v_text(164.0), "+590 km/h (+164 m/s)")
	assert_eq(Units.delta_v_text(-40.0), "-144 km/h (-40 m/s)")
	assert_eq(Units.delta_v_text(0.0), "0 km/h (0 m/s)")
