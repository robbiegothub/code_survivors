extends Node

# Retakes the pictures used in the README. How to run it is in the README.md next to this file.

const FOLDER := "res://docs/screenshots/"
const MAIN := preload("res://Scenes/Main.tscn")
const SEED := 7

var main: Node
var player: Node2D
var _walked := 0.0

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the editor and level-up screens pause the game

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	get_tree().current_scene = null  # so this node stays when the game takes that slot
	# A save of our own, so the player's real progress is never touched.
	var save := "user://screenshot_progress.cfg"
	Progress.use_file(save)
	seed(SEED)

	await _start_run()
	main.level_up_screen.show_choices(BlockCatalog.get_random_grants(3))
	await _save("level_up")

	await _start_run()
	_learn_blocks()
	main.block_editor.open()
	main.block_editor.graph.zoom = 0.85
	main.block_editor.graph.scroll_offset = Vector2.ZERO
	await _save("block_editor")
	main.block_editor._close()
	_grow_stronger()
	_skip_to(560.0)
	for kind in main.stage.data["enemies"]:
		main.get_node("Spawner")._kinds_seen[kind["name"]] = true  # no banners over the picture
	await _play(16.0)
	await _save("battle")

	_skip_to(600.0)
	while _boss() == null or not _boss()._started:
		await _play(0.1)
	await _play(3.2)  # the exit opens at 3 seconds
	player.global_position = _boss().global_position + Vector2(270, 90)  # so nothing overlaps
	await _play(0.4, false)
	await _save("boss")

	if FileAccess.file_exists(save):
		DirAccess.remove_absolute(save)
	get_tree().quit()

func _start_run() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_packed(MAIN)
	await get_tree().scene_changed
	main = get_tree().current_scene
	player = get_tree().get_first_node_in_group("player")
	await get_tree().process_frame

# A small program with a loop, a sensor and a second event.
func _learn_blocks() -> void:
	for type in [&"number", &"number", &"repeat", &"on_kill", &"cluster_center", &"damage_area"]:
		BlockCatalog.apply_grant(type)
	var program := WeaponProgram.new()
	program.add_node(BlockNode.new(&"tick", &"on_fire_tick", {}, Vector2(40, 70)))
	program.add_node(BlockNode.new(&"three", &"number", { "value": 3 }, Vector2(40, 190)))
	program.add_node(BlockNode.new(&"repeat", &"repeat", {}, Vector2(340, 90)))
	program.add_node(BlockNode.new(&"nearest", &"find_nearest_enemy", {}, Vector2(340, 270)))
	program.add_node(BlockNode.new(&"shoot", &"shoot_toward", {}, Vector2(660, 160)))
	program.add_node(BlockNode.new(&"kill", &"on_kill", {}, Vector2(40, 370)))
	program.add_node(BlockNode.new(&"crowd", &"cluster_center", {}, Vector2(40, 460)))
	program.add_node(BlockNode.new(&"four", &"number", { "value": 4 }, Vector2(40, 550)))
	program.add_node(BlockNode.new(&"area", &"damage_area", {}, Vector2(340, 410)))
	program.connect_ports(&"tick", &"next", &"repeat", &"exec")
	program.connect_ports(&"three", &"value", &"repeat", &"times")
	program.connect_ports(&"repeat", &"body", &"shoot", &"exec")
	program.connect_ports(&"nearest", &"enemy", &"shoot", &"target")
	program.connect_ports(&"kill", &"next", &"area", &"exec")
	program.connect_ports(&"crowd", &"pos", &"area", &"center")
	program.connect_ports(&"four", &"value", &"area", &"radius")
	player.get_node("WeaponController").set_program(program)

# Roughly what a player has late in the stage.
func _grow_stronger() -> void:
	main._pending_level_ups = 1  # as if a card were still waiting, so new levels don't open one
	player.gain_xp(1000)
	var ranks := { &"more_ram": 5, &"caching": 2, &"sample_size": 1, &"bandwidth": 2 }
	for upgrade in ranks:
		for i in ranks[upgrade]:
			BlockCatalog.apply_grant(upgrade)

# Lets the game run. The player stays alive, and walks in circles unless told not to.
func _play(seconds: float, walk := true) -> void:
	var left := seconds
	while left > 0.0:
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
		if main._ended:
			push_error("The run ended before the pictures were taken. Try another SEED.")
			get_tree().quit(1)
			return
		player.current_health = maxi(player.current_health, int(player.max_health * 0.7))
		_walked += get_physics_process_delta_time()
		var turn := _walked * 2.2
		_hold(&"move_left", &"move_right", cos(turn) if walk else 0.0)
		_hold(&"move_up", &"move_down", sin(turn) if walk else 0.0)

func _boss() -> Node2D:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.get("is_boss"):
			return enemy
	return null

func _skip_to(seconds: float) -> void:
	main.get_node("Spawner").stage_time = seconds
	main.run_time = seconds

func _hold(less: StringName, more: StringName, amount: float) -> void:
	Input.action_release(less if amount > 0.0 else more)
	Input.action_press(more if amount > 0.0 else less, absf(amount))

func _save(picture: String) -> void:
	for i in 5:  # let the layout settle
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(ProjectSettings.globalize_path(FOLDER + picture + ".png"))
	print("%s: %s" % [picture, error_string(error)])
