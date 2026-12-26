extends Node

# Paths to all our scenes in one place — easy to change later
const MAIN_MENU := "res://scenes/MainMenu.tscn"
const GAME := "res://scenes/Main.tscn"

func go_to_menu() -> void:
	get_tree().paused = false  # the tree stays paused across scene changes otherwise
	get_tree().change_scene_to_file(MAIN_MENU)

func start_game() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME)

# True if a pausing overlay (level-up screen, block editor, pause menu) other than
# `except` is showing. Only one may be open at a time: each unpauses when it closes.
func is_overlay_open(except: CanvasLayer = null) -> bool:
	for overlay in get_tree().get_nodes_in_group("pausing_overlay"):
		if overlay != except and overlay.visible:
			return true
	return false

func quit_game() -> void:
	get_tree().quit()
