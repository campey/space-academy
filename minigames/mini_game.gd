class_name MiniGame
extends Control
## Base for mini-games. A game takes a level, lets the player make one attempt
## at a time, and emits the graded result. The lesson player owns retries.

signal attempt_finished(result: Dictionary)

var level: Dictionary = {}
var skin := "meerkat"


func setup(lv: Dictionary, skin_name: String) -> void:
	level = lv
	skin = skin_name
	_on_setup()


## Put the game back to its start state for another attempt.
func reset() -> void:
	_on_setup()


## Play the level's stored reference solution. Used by tests and demos.
func apply_reference() -> void:
	pass


func _on_setup() -> void:
	pass
