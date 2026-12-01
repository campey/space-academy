class_name MiniGame
extends Control
## Base for mini-games. A game takes a level, lets the player make one attempt
## at a time, and emits the graded result. The lesson player owns retries.

signal attempt_finished(result: Dictionary)

var level: Dictionary = {}
var skin := "meerkat"
var _anim := "idle"
var _anim_t := 0.0
var _board_t := 0.0  # seconds since the level started: the meerkit climbs into the rocket


func setup(lv: Dictionary, skin_name: String) -> void:
	level = lv
	skin = skin_name
	_board_t = 0.0
	_on_setup()


## Put the game back to its start state for another attempt.
func reset() -> void:
	_on_setup()


## True if the attempt just graded used only typed (flight computer) numbers.
func attempt_was_calculated() -> bool:
	return false


## Play the level's stored reference solution. Used by tests and demos.
func apply_reference() -> void:
	pass


func _on_setup() -> void:
	pass


## Advance the mascot animation; switching animations restarts it.
func _tick_anim(delta: float, wanted: String) -> void:
	if wanted != _anim:
		_anim = wanted
		_anim_t = 0.0
	_anim_t += delta
	_board_t += delta
