class_name Units
extends RefCounted
## Display units. The simulation works in m/s. Players see km/h for a feel of
## the speed and m/s alongside it, because that is the unit KSA itself shows.

const MPS_TO_KMH := 3.6


static func kmh(metres_per_second: float) -> float:
	return metres_per_second * MPS_TO_KMH


## e.g. "10,782 km/h".
static func kmh_text(metres_per_second: float) -> String:
	return "%s km/h" % _grouped(roundi(kmh(metres_per_second)))


## e.g. "2,995 m/s".
static func mps_text(metres_per_second: float) -> String:
	return "%s m/s" % _grouped(roundi(metres_per_second))


## Both, for learning: "10,782 km/h (2,995 m/s)".
static func speed_text(metres_per_second: float) -> String:
	return "%s (%s)" % [kmh_text(metres_per_second), mps_text(metres_per_second)]


## A signed change in speed, in both units: "+590 km/h (+164 m/s)".
static func delta_v_text(metres_per_second: float) -> String:
	var sign := "+" if metres_per_second > 0.0 else ("-" if metres_per_second < 0.0 else "")
	var m := absf(metres_per_second)
	if sign == "":
		return speed_text(0.0)
	return "%s%s (%s%s)" % [sign, kmh_text(m), sign, mps_text(m)]


static func _grouped(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if n < 0 else "") + out
