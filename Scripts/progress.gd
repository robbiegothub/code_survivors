extends Node

# Autoload. What the player keeps between runs: how many stages are unlocked.

const Stages := preload("res://Scripts/stages.gd")

var unlocked := 1
var _path := "user://progress.cfg"

func _ready() -> void:
	use_file(_path)

# Tests use a file of their own, so they never touch the player's.
func use_file(path: String) -> void:
	_path = path
	var file := ConfigFile.new()
	file.load(path)  # missing or unreadable: start from the beginning
	var saved: Variant = file.get_value("stages", "unlocked", 1)
	unlocked = clampi(saved, 1, Stages.ALL.size()) if saved is int else 1

func is_unlocked(stage: int) -> bool:
	return stage < unlocked

# Returns whether this is news.
func unlock(stage: int) -> bool:
	if is_unlocked(stage) or stage >= Stages.ALL.size():
		return false
	unlocked = stage + 1
	var file := ConfigFile.new()
	file.set_value("stages", "unlocked", unlocked)
	if file.save(_path) != OK:
		push_error("Couldn't save progress to %s" % _path)
	return true
