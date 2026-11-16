class_name AttemptLog
extends RefCounted
## The launches made on the current level (the "mission"): what was tried and
## what happened. Cleared when a new level starts, kept across retries.

var entries: Array = []


## Log an attempt the moment it happens. `label` says what the player did
## (its inputs); `data` carries any numbers worth keeping. The outcome stays
## hidden until resolve_last, so the log never predicts the future.
func add(label: String, path: PackedVector2Array = PackedVector2Array(), data: Dictionary = {}) -> Dictionary:
	var e := {
		"number": entries.size() + 1,
		"label": label,
		"path": path,
		"resolved": false,
		"summary": "",
		"passed": false,
	}
	e.merge(data, true)
	entries.append(e)
	return e


## Fill in the outcome of the most recent launch once its flight is complete.
func resolve_last(summary: String, passed: bool) -> void:
	if entries.is_empty():
		return
	var e: Dictionary = entries[entries.size() - 1]
	e.summary = summary
	e.passed = passed
	e.resolved = true


func has_pending() -> bool:
	return not entries.is_empty() and not entries[entries.size() - 1].resolved


## The last `count` entries, newest first.
func recent(count: int) -> Array:
	var out: Array = []
	for i in range(entries.size() - 1, maxi(entries.size() - 1 - count, -1), -1):
		out.append(entries[i])
	return out


func clear() -> void:
	entries.clear()


## One short line saying what a result was.
static func describe(r: Dictionary) -> String:
	match r.outcome:
		"escaped":
			return "Escaped"
		"orbit":
			return "Orbit, high %s, low %s" % [GoalEvaluator.km(r.apoapsis_alt), GoalEvaluator.km(r.periapsis_alt)]
	if r.get("landing_distance") != null:
		var d: float = r.landing_distance
		return "Landed %s %s" % [GoalEvaluator.km(absf(d)), "ahead" if d >= 0.0 else "behind"]
	return "Fell back, peak %s" % GoalEvaluator.km(r.apoapsis_alt)
